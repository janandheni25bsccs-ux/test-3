import 'dart:math' as math;

import '../models/calendar_event.dart';
import '../models/meeting_slot.dart';
import 'calendar_utils.dart';

/// Finds open [MeetingSlot]s that fit inside the working window of each day
/// in [MeetingSlotQuery.daysAhead], avoiding every supplied [occurrences].
///
/// Candidate starts are spaced by [MeetingSlotQuery.stepMinutes] from the
/// start of the working window. Slots never start in the past relative to
/// [now], never overlap a busy occurrence (back-to-back is allowed), and all
/// timer boundaries are local, timezone-naive values like the rest of the app.
///
/// [occurrences] should already be expanded (recurring events included) and
/// cover the search range. Source selection is the caller's responsibility.
///
/// When [MeetingSlotQuery.bufferMinutes] is positive, timed events are padded
/// on both sides before slots are checked, so a gap between meetings is only
/// suggested if the buffer fits too. All-day events block their own day without
/// extending into the day before or after.
List<MeetingSlot> findAvailableMeetingSlots({
  required DateTime now,
  required List<EventOccurrence> occurrences,
  required MeetingSlotQuery query,
}) {
  final duration = query.durationMinutes;
  final daysAhead = query.daysAhead;
  final step = math.max(1, query.stepMinutes);
  final buffer = math.max(0, query.bufferMinutes);
  final dayStart = math.min(24 * 60, math.max(0, query.dayStartMinutes));
  final dayEnd = math.min(24 * 60, math.max(0, query.dayEndMinutes));
  if (duration <= 0 || daysAhead <= 0 || dayEnd - dayStart < duration) {
    return const <MeetingSlot>[];
  }

  final firstDay = dateOnly(now);
  final slotSpan = Duration(minutes: duration);
  final stepSpan = Duration(minutes: step);
  final slots = <MeetingSlot>[];

  for (var offset = 0; offset < daysAhead; offset++) {
    final day = addDays(firstDay, offset);
    if (query.weekdaysOnly && day.weekday >= DateTime.saturday) continue;

    final midnight = DateTime(day.year, day.month, day.day);
    final windowStart = midnight.add(Duration(minutes: dayStart));
    final windowEnd = midnight.add(Duration(minutes: dayEnd));
    if (!windowEnd.isAfter(windowStart)) continue;

    final busy = <({DateTime start, DateTime end})>[];
    for (final occurrence in occurrences) {
      final padding = occurrence.event.allDay
          ? Duration.zero
          : Duration(minutes: buffer);
      final busyStart = occurrence.start.subtract(padding);
      final busyEnd = occurrence.end.add(padding);
      if (!busyEnd.isAfter(windowStart) || !busyStart.isBefore(windowEnd)) {
        continue;
      }
      final start = busyStart.isBefore(windowStart) ? windowStart : busyStart;
      final end = busyEnd.isAfter(windowEnd) ? windowEnd : busyEnd;
      if (end.isAfter(start)) busy.add((start: start, end: end));
    }

    for (
      var candidate = windowStart;
      !candidate.add(slotSpan).isAfter(windowEnd);
      candidate = candidate.add(stepSpan)
    ) {
      if (candidate.isBefore(now)) continue;
      final candidateEnd = candidate.add(slotSpan);
      final overlaps = busy.any(
        (block) =>
            candidate.isBefore(block.end) && candidateEnd.isAfter(block.start),
      );
      if (!overlaps) {
        slots.add(MeetingSlot(start: candidate, end: candidateEnd));
      }
    }
  }

  return slots;
}

/// Automatically picks up to [limit] of the most suitable clear meeting slots.
///
/// Slots come from [findAvailableMeetingSlots], so they already respect the
/// working window, duration, weekday rule, buffer and busy occurrences. They
/// are then ranked to favour mid-morning and afternoon starts, the query's
/// [MeetingSlotQuery.timeOfDay] preference, breathing room before and after
/// busy events, hour/half-hour starts, and sooner days.
///
/// Picks are kept apart (at least 90 minutes or twice the meeting length on
/// the same day) so the suggestions are distinct alternatives instead of
/// adjacent quarter-hour duplicates. If there are not enough spaced-out slots,
/// the gap is relaxed while still avoiding duplicate picks.
List<MeetingSuggestion> suggestMeetingSlots({
  required DateTime now,
  required List<EventOccurrence> occurrences,
  required MeetingSlotQuery query,
  int limit = 3,
}) {
  if (limit <= 0) return const <MeetingSuggestion>[];
  final slots = findAvailableMeetingSlots(
    now: now,
    occurrences: occurrences,
    query: query,
  );
  if (slots.isEmpty) return const <MeetingSuggestion>[];

  final timedBusy = <EventOccurrence>[
    for (final occurrence in occurrences)
      if (!occurrence.event.allDay && occurrence.end.isAfter(occurrence.start))
        occurrence,
  ];
  final today = dateOnly(now);
  final scored =
      <_ScoredSlot>[
        for (final slot in slots)
          _scoreMeetingSlot(
            slot: slot,
            timedBusy: timedBusy,
            today: today,
            timeOfDay: query.timeOfDay,
          ),
      ]..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        if (byScore != 0) return byScore;
        return a.slot.start.compareTo(b.slot.start);
      });

  final picked = <_ScoredSlot>[];
  final preferredGap = math.max(90, query.durationMinutes * 2);
  final minimumGap = math.max(1, query.durationMinutes);
  for (final gap in <int>[preferredGap, minimumGap, 0]) {
    for (final candidate in scored) {
      if (picked.length >= limit) break;
      if (picked.any((item) => item.slot == candidate.slot)) continue;
      if (gap > 0 && !_isSeparated(candidate.slot, picked, gap)) continue;
      picked.add(candidate);
    }
    if (picked.length >= limit) break;
  }

  return <MeetingSuggestion>[
    for (final item in picked)
      MeetingSuggestion(
        slot: item.slot,
        score: item.score,
        reason: item.reason,
      ),
  ];
}

bool _isSeparated(
  MeetingSlot candidate,
  List<_ScoredSlot> picked,
  int minimumMinutes,
) {
  for (final item in picked) {
    if (!isSameDay(item.slot.start, candidate.start)) continue;
    if (candidate.start.difference(item.slot.start).inMinutes.abs() <
        minimumMinutes) {
      return false;
    }
  }
  return true;
}

_ScoredSlot _scoreMeetingSlot({
  required MeetingSlot slot,
  required List<EventOccurrence> timedBusy,
  required DateTime today,
  required MeetingTimeOfDay timeOfDay,
}) {
  final midpoint = slot.start.add(
    Duration(milliseconds: slot.duration.inMilliseconds ~/ 2),
  );
  final midpointMinutes = midpoint.hour * 60 + midpoint.minute;
  final band = timeOfDayBand(midpointMinutes);
  var score =
      100 + band.score + timeOfDayPreferenceScore(midpointMinutes, timeOfDay);

  final startMinute = slot.start.minute;
  if (startMinute == 0) {
    score += 8;
  } else if (startMinute == 30) {
    score += 6;
  } else if (startMinute == 15 || startMinute == 45) {
    score += 2;
  }

  var gapBefore = 240;
  var gapAfter = 240;
  for (final busy in timedBusy) {
    if (!busy.end.isAfter(slot.start)) {
      final gap = slot.start.difference(busy.end).inMinutes;
      if (gap < gapBefore) gapBefore = gap;
    } else if (!busy.start.isBefore(slot.end)) {
      final gap = busy.start.difference(slot.end).inMinutes;
      if (gap < gapAfter) gapAfter = gap;
    }
  }
  gapBefore = math.max(0, gapBefore);
  gapAfter = math.max(0, gapAfter);
  score += (math.min(gapBefore, 30) / 30 * 10).round();
  score += (math.min(gapAfter, 30) / 30 * 10).round();

  final dayOffset = dateOnly(slot.start).difference(today).inDays;
  if (dayOffset > 0) score -= math.min(dayOffset, 14) * 2;

  return _ScoredSlot(
    slot: slot,
    score: score,
    reason: _suggestionReason(band.label, gapBefore, gapAfter),
  );
}

({int score, String label}) timeOfDayBand(int minutes) {
  if (minutes >= 10 * 60 && minutes < 12 * 60) {
    return (score: 30, label: 'Mid-morning');
  }
  if (minutes >= 14 * 60 && minutes < 16 * 60) {
    return (score: 30, label: 'Afternoon');
  }
  if (minutes >= 9 * 60 && minutes < 10 * 60) {
    return (score: 16, label: 'Morning');
  }
  if (minutes >= 13 * 60 && minutes < 14 * 60) {
    return (score: 14, label: 'Early afternoon');
  }
  if (minutes >= 16 * 60 && minutes < 17 * 60) {
    return (score: 14, label: 'Late afternoon');
  }
  if (minutes >= 12 * 60 && minutes < 13 * 60) {
    return (score: -8, label: 'Lunch hour');
  }
  if (minutes >= 8 * 60 && minutes < 9 * 60) {
    return (score: 6, label: 'Early morning');
  }
  if (minutes >= 17 * 60 && minutes < 18 * 60) {
    return (score: 4, label: 'End of day');
  }
  if (minutes < 8 * 60) return (score: -12, label: 'Early start');
  return (score: -12, label: 'Evening');
}

/// Soft nudge toward the user's preferred part of the day. Morning and
/// afternoon keep the existing mid-morning/afternoon quality within them, so
/// a 10 AM start still beats an 8 AM one for morning people.
int timeOfDayPreferenceScore(int midpointMinutes, MeetingTimeOfDay preference) {
  switch (preference) {
    case MeetingTimeOfDay.any:
      return 0;
    case MeetingTimeOfDay.morning:
      if (midpointMinutes < 12 * 60) return 40;
      if (midpointMinutes < 13 * 60) return -10;
      return -25;
    case MeetingTimeOfDay.afternoon:
      if (midpointMinutes >= 13 * 60) return 40;
      if (midpointMinutes >= 12 * 60) return 0;
      return -25;
  }
}

String _suggestionReason(String period, int gapBefore, int gapAfter) {
  final hasRoomBefore = gapBefore >= 15;
  final hasRoomAfter = gapAfter >= 15;
  if (hasRoomBefore && hasRoomAfter) {
    return '$period · breathing room before & after';
  }
  if (hasRoomBefore) return '$period · time to settle in';
  if (hasRoomAfter) return '$period · room to wrap up';
  return '$period · clear on your calendars';
}

class _ScoredSlot {
  const _ScoredSlot({
    required this.slot,
    required this.score,
    required this.reason,
  });

  final MeetingSlot slot;
  final int score;
  final String reason;
}
