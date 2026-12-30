import 'dart:math' as math;

import '../models/calendar_event.dart';
import '../models/focus_time.dart';
import '../models/meeting_slot.dart';
import 'calendar_utils.dart';
import 'meeting_slot_utils.dart';

/// Plans automatic focus blocks for the next seven days.
///
/// Existing focus-category occurrences in the window count toward
/// [FocusPreferences.blocksPerWeek]. Any remaining blocks are picked from
/// clear slots found by [findAvailableMeetingSlots], so they respect the
/// preferred working hours, weekday rule, buffer, and every supplied busy
/// occurrence (including all-day events).
///
/// Clear slots are ranked by time-of-day fit, alignment to the hour or half
/// hour, breathing room around other events, how soon they are, and whether
/// the day is still free of focus time. Blocks are spread across different
/// days first; extra blocks only share a day when there are not enough free
/// days to reach the weekly goal.
FocusSchedulePlan planFocusSchedule({
  required DateTime now,
  required List<EventOccurrence> occurrences,
  FocusPreferences preferences = const FocusPreferences(),
}) {
  final query = preferences.toQuery();
  final rangeStart = dateOnly(now);
  final rangeEnd = addDays(rangeStart, query.daysAhead);
  final existingBlocks = countFocusBlocks(
    occurrences: occurrences,
    rangeStart: rangeStart,
    rangeEnd: rangeEnd,
  );
  final targetBlocks = preferences.blocksPerWeek;
  final needed = math.max(0, targetBlocks - existingBlocks);
  if (needed == 0) {
    return FocusSchedulePlan(
      suggestions: const <FocusBlockSuggestion>[],
      existingBlocks: existingBlocks,
      targetBlocks: targetBlocks,
    );
  }

  final slots = findAvailableMeetingSlots(
    now: now,
    occurrences: occurrences,
    query: query,
  );
  if (slots.isEmpty) {
    return FocusSchedulePlan(
      suggestions: const <FocusBlockSuggestion>[],
      existingBlocks: existingBlocks,
      targetBlocks: targetBlocks,
    );
  }

  final focusDays = <DateTime>{
    for (final occurrence in occurrences)
      if (occurrence.event.categoryId == focusCategoryId &&
          !occurrence.event.allDay &&
          occurrence.end.isAfter(occurrence.start) &&
          occurrence.end.isAfter(rangeStart) &&
          occurrence.start.isBefore(rangeEnd))
        dateOnly(occurrence.start),
  };
  final timedBusy = <EventOccurrence>[
    for (final occurrence in occurrences)
      if (!occurrence.event.allDay && occurrence.end.isAfter(occurrence.start))
        occurrence,
  ];
  final today = dateOnly(now);
  final scored =
      <_ScoredFocusSlot>[
        for (final slot in slots)
          _scoreFocusSlot(
            slot: slot,
            timedBusy: timedBusy,
            today: today,
            existingFocusDays: focusDays,
            timeOfDay: preferences.timeOfDay,
          ),
      ]..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        if (byScore != 0) return byScore;
        return a.slot.start.compareTo(b.slot.start);
      });

  final picked = <_ScoredFocusSlot>[];
  // First pass: at most one block per day so deep work is spread out.
  for (final candidate in scored) {
    if (picked.length >= needed) break;
    if (picked.any(
      (item) => isSameDay(item.slot.start, candidate.slot.start),
    )) {
      continue;
    }
    picked.add(candidate);
  }

  // Only when free days are scarce, allow a second block on a day as long as
  // it stays clear of the blocks already picked.
  for (final gap in <int>[math.max(30, preferences.bufferMinutes), 0]) {
    if (picked.length >= needed) break;
    for (final candidate in scored) {
      if (picked.length >= needed) break;
      if (picked.any((item) => item.slot == candidate.slot)) continue;
      if (!_isSeparatedFromPicked(candidate.slot, picked, gap)) continue;
      picked.add(candidate);
    }
  }

  picked.sort((a, b) => a.slot.start.compareTo(b.slot.start));
  return FocusSchedulePlan(
    suggestions: <FocusBlockSuggestion>[
      for (final item in picked)
        FocusBlockSuggestion(
          slot: item.slot,
          score: item.score,
          reason: item.reason,
        ),
    ],
    existingBlocks: existingBlocks,
    targetBlocks: targetBlocks,
  );
}

/// Counts timed focus-category occurrences that touch the planning window.
int countFocusBlocks({
  required List<EventOccurrence> occurrences,
  required DateTime rangeStart,
  required DateTime rangeEnd,
}) {
  var count = 0;
  for (final occurrence in occurrences) {
    if (occurrence.event.categoryId != focusCategoryId) continue;
    if (occurrence.event.allDay) continue;
    if (!occurrence.end.isAfter(occurrence.start)) continue;
    if (!occurrence.end.isAfter(rangeStart)) continue;
    if (!occurrence.start.isBefore(rangeEnd)) continue;
    count++;
  }
  return count;
}

bool _isSeparatedFromPicked(
  MeetingSlot candidate,
  List<_ScoredFocusSlot> picked,
  int gapMinutes,
) {
  for (final item in picked) {
    if (!isSameDay(item.slot.start, candidate.start)) continue;
    final gap = Duration(minutes: gapMinutes);
    if (candidate.start.isBefore(item.slot.end.add(gap)) &&
        item.slot.start.isBefore(candidate.end.add(gap))) {
      return false;
    }
  }
  return true;
}

_ScoredFocusSlot _scoreFocusSlot({
  required MeetingSlot slot,
  required List<EventOccurrence> timedBusy,
  required DateTime today,
  required Set<DateTime> existingFocusDays,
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

  final day = dateOnly(slot.start);
  final dayOffset = day.difference(today).inDays;
  if (dayOffset > 0) score -= math.min(dayOffset, 14) * 2;
  if (existingFocusDays.contains(day)) {
    score -= 12;
  } else {
    score += 12;
  }

  return _ScoredFocusSlot(
    slot: slot,
    score: score,
    reason: _focusReason(band.label, gapBefore, gapAfter),
  );
}

String _focusReason(String period, int gapBefore, int gapAfter) {
  final hasRoomBefore = gapBefore >= 15;
  final hasRoomAfter = gapAfter >= 15;
  if (hasRoomBefore && hasRoomAfter) {
    return '$period · clear runway before & after';
  }
  if (hasRoomBefore) return '$period · time to settle in';
  if (hasRoomAfter) return '$period · room to wrap up';
  return '$period · clear on your calendars';
}

class _ScoredFocusSlot {
  const _ScoredFocusSlot({
    required this.slot,
    required this.score,
    required this.reason,
  });

  final MeetingSlot slot;
  final int score;
  final String reason;
}
