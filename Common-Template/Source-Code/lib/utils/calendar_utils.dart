import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/calendar_event.dart';

/// Calendar-aware date helpers. All dates are local, timezone-naive values.
DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool isSameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

bool isSameMinute(DateTime a, DateTime b) =>
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day &&
    a.hour == b.hour &&
    a.minute == b.minute;

DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days, date.hour, date.minute);

DateTime addMonths(DateTime date, int months) {
  // Work in absolute month indices so negative offsets borrow correctly
  // (Dart's `~/` truncates toward zero and `%` keeps the dividend's sign).
  final targetMonthIndex = (date.year * 12) + (date.month - 1) + months;
  final year = (targetMonthIndex / 12).floor();
  final month = targetMonthIndex - (year * 12) + 1;
  final lastDay = daysInMonth(year, month);
  return DateTime(
    year,
    month,
    math.min(date.day, lastDay),
    date.hour,
    date.minute,
  );
}

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// [weekStartsOn] follows [DateTime] conventions: 1 = Monday … 7 = Sunday.
DateTime startOfWeek(DateTime date, int weekStartsOn) {
  final normalized = dateOnly(date);
  final delta = (normalized.weekday - weekStartsOn + 7) % 7;
  return addDays(normalized, -delta);
}

/// Returns 42 consecutive days covering the month grid (6 weeks).
List<DateTime> monthGridDays(DateTime month, int weekStartsOn) {
  final first = DateTime(month.year, month.month, 1);
  final gridStart = startOfWeek(first, weekStartsOn);
  return List<DateTime>.generate(42, (index) => addDays(gridStart, index));
}

List<DateTime> weekDays(DateTime anchor, int weekStartsOn) {
  final first = startOfWeek(anchor, weekStartsOn);
  return List<DateTime>.generate(7, (index) => addDays(first, index));
}

int minutesOfDay(DateTime date) => date.hour * 60 + date.minute;

DateTime combineDateAndTime(DateTime date, TimeOfDay time) =>
    DateTime(date.year, date.month, date.day, time.hour, time.minute);

TimeOfDay timeOfDayFromDate(DateTime date) =>
    TimeOfDay(hour: date.hour, minute: date.minute);

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Compact label such as "Tue, 29 Dec".
String mediumDateLabel(DateTime date) => DateFormat('EEE, d MMM').format(date);

String formatTimeOfDay(TimeOfDay time, {bool use24Hour = false}) {
  if (use24Hour) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final period = time.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $period';
}

String formatClock(DateTime date, {bool use24Hour = false}) =>
    formatTimeOfDay(timeOfDayFromDate(date), use24Hour: use24Hour);

String formatHourLabel(int hour, {bool use24Hour = false}) {
  if (use24Hour) {
    return '${hour.toString().padLeft(2, '0')}:00';
  }
  final displayHour = hour % 12 == 0 ? 12 : hour % 12;
  return '$displayHour ${hour < 12 ? 'AM' : 'PM'}';
}

String formatTimeRange(
  DateTime start,
  DateTime end, {
  bool use24Hour = false,
  bool multiDay = true,
}) {
  final startLabel = formatClock(start, use24Hour: use24Hour);
  final sameDay = isSameDay(start, end) || (end.hour == 0 && end.minute == 0 && isSameDay(start, addDays(end, -1)));
  if (!sameDay && multiDay) {
    return '$startLabel – ${DateFormat('EEE d MMM').format(end)}';
  }
  final endLabel = formatClock(end, use24Hour: use24Hour);
  return '$startLabel – $endLabel';
}

String formatEventTime(
  EventOccurrence occurrence, {
  bool use24Hour = false,
}) {
  if (occurrence.event.allDay) {
    final days = occurrence.event.allDayCount;
    return days <= 1 ? 'All day' : 'All day · $days days';
  }
  return formatTimeRange(
    occurrence.start,
    occurrence.end,
    use24Hour: use24Hour,
  );
}

String formatDurationCompact(Duration duration) {
  final totalMinutes = duration.inMinutes;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

String reminderLabel(int? minutes) {
  switch (minutes) {
    case null:
      return 'No reminder';
    case 0:
      return 'At start time';
    case 10:
      return '10 minutes before';
    case 30:
      return '30 minutes before';
    case 60:
      return '1 hour before';
    case 1440:
      return '1 day before';
    default:
      return '$minutes minutes before';
  }
}

const Map<int?, String> reminderOptions = {
  null: 'No reminder',
  0: 'At start time',
  10: '10 minutes before',
  30: '30 minutes before',
  60: '1 hour before',
  1440: '1 day before',
};

/// Adds [step] recurrence periods to [origin], clamping the day of month.
DateTime addRecurrenceStep(DateTime origin, Recurrence recurrence, int step) {
  switch (recurrence) {
    case Recurrence.none:
      return origin;
    case Recurrence.daily:
      return DateTime(
        origin.year,
        origin.month,
        origin.day + step,
        origin.hour,
        origin.minute,
      );
    case Recurrence.weekly:
      return DateTime(
        origin.year,
        origin.month,
        origin.day + step * 7,
        origin.hour,
        origin.minute,
      );
    case Recurrence.monthly:
      return addMonths(origin, step);
    case Recurrence.yearly:
      return addMonths(origin, step * 12);
  }
}

/// Creates all occurrences of [event] overlapping `[rangeStart, rangeEnd)`.
List<EventOccurrence> expandEvent(
  CalendarEvent event,
  DateTime rangeStart,
  DateTime rangeEnd,
) {
  if (!event.end.isAfter(event.start)) return const [];

  if (event.recurrence == Recurrence.none) {
    if (event.start.isBefore(rangeEnd) && event.end.isAfter(rangeStart)) {
      return [EventOccurrence(event: event, start: event.start, end: event.end)];
    }
    return const [];
  }

  final duration = event.end.difference(event.start);
  final origin = event.start;
  var step = 0;

  // Skip straight to the first plausible occurrence for the requested range.
  switch (event.recurrence) {
    case Recurrence.daily:
      step = math.max(0, rangeStart.difference(origin).inDays - 1);
      break;
    case Recurrence.weekly:
      step = math.max(0, rangeStart.difference(origin).inDays ~/ 7 - 1);
      break;
    case Recurrence.monthly:
      step = math.max(
        0,
        (rangeStart.year - origin.year) * 12 +
            (rangeStart.month - origin.month) -
            1,
      );
      break;
    case Recurrence.yearly:
      step = math.max(0, rangeStart.year - origin.year - 1);
      break;
    case Recurrence.none:
      break;
  }

  final result = <EventOccurrence>[];
  for (var guard = 0; guard < 20000; guard++) {
    final occurrenceStart = addRecurrenceStep(origin, event.recurrence, step);
    if (!occurrenceStart.isBefore(rangeEnd)) break;

    DateTime occurrenceEnd;
    if (event.allDay) {
      final dayCount = event.allDayCount;
      occurrenceEnd = DateTime(
        occurrenceStart.year,
        occurrenceStart.month,
        occurrenceStart.day + dayCount,
      );
    } else {
      occurrenceEnd = occurrenceStart.add(duration);
    }

    if (occurrenceStart.isBefore(rangeEnd) &&
        occurrenceEnd.isAfter(rangeStart)) {
      result.add(
        EventOccurrence(
          event: event,
          start: occurrenceStart,
          end: occurrenceEnd,
        ),
      );
    }
    step++;
  }
  return result;
}

int compareOccurrences(EventOccurrence a, EventOccurrence b) {
  if (a.event.allDay != b.event.allDay) {
    return a.event.allDay ? -1 : 1;
  }
  final byStart = a.start.compareTo(b.start);
  if (byStart != 0) return byStart;
  return a.event.title.toLowerCase().compareTo(b.event.title.toLowerCase());
}

/// Finds the next occurrence of [event] at or after [from] (or the first one
/// when the series has already ended within a reasonable search window).
EventOccurrence? nextOccurrenceOf(CalendarEvent event, DateTime from) {
  final start = dateOnly(from);
  final windowEnd = DateTime(start.year, start.month, start.day + 366);
  if (event.recurrence == Recurrence.none) {
    return EventOccurrence(event: event, start: event.start, end: event.end);
  }
  final found = expandEvent(event, start, windowEnd);
  if (found.isNotEmpty) return found.first;
  return null;
}

/// Layout information for overlapping timed events in a day column.
class TimedEventLayout {
  const TimedEventLayout({
    required this.occurrence,
    required this.column,
    required this.columnCount,
  });

  final EventOccurrence occurrence;
  final int column;
  final int columnCount;
}

/// Greedy column packing for overlapping timed events, clamped to [day].
List<TimedEventLayout> layoutTimedEvents(
  List<EventOccurrence> occurrences,
  DateTime day,
) {
  final dayStart = dateOnly(day);
  final dayEnd = addDays(dayStart, 1);

  final items = <({EventOccurrence occ, DateTime start, DateTime end})>[];
  for (final occ in occurrences) {
    if (occ.event.allDay) continue;
    if (!occ.end.isAfter(dayStart) || !occ.start.isBefore(dayEnd)) continue;
    final start = occ.start.isBefore(dayStart) ? dayStart : occ.start;
    final end = occ.end.isAfter(dayEnd) ? dayEnd : occ.end;
    if (!end.isAfter(start)) continue;
    items.add((occ: occ, start: start, end: end));
  }
  items.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    final byEnd = b.end.compareTo(a.end);
    if (byEnd != 0) return byEnd;
    return a.occ.event.title.compareTo(b.occ.event.title);
  });

  final result = <TimedEventLayout>[];

  var index = 0;
  while (index < items.length) {
    final cluster = <({EventOccurrence occ, DateTime start, DateTime end})>[];
    var clusterEnd = items[index].end;
    var cursor = index;
    while (cursor < items.length && items[cursor].start.isBefore(clusterEnd)) {
      cluster.add(items[cursor]);
      if (items[cursor].end.isAfter(clusterEnd)) {
        clusterEnd = items[cursor].end;
      }
      cursor++;
    }

    final columnEnds = <DateTime>[];
    final assigned = <({EventOccurrence occ, int column})>[];
    for (final item in cluster) {
      var placed = false;
      for (var column = 0; column < columnEnds.length; column++) {
        if (!columnEnds[column].isAfter(item.start)) {
          columnEnds[column] = item.end;
          assigned.add((occ: item.occ, column: column));
          placed = true;
          break;
        }
      }
      if (!placed) {
        columnEnds.add(item.end);
        assigned.add((occ: item.occ, column: columnEnds.length - 1));
      }
    }

    for (final entry in assigned) {
      result.add(
        TimedEventLayout(
          occurrence: entry.occ,
          column: entry.column,
          columnCount: columnEnds.length,
        ),
      );
    }
    index = cursor;
  }

  // Keep output in chronological order for predictable rendering and tests.
  result.sort((a, b) => a.occurrence.start.compareTo(b.occurrence.start));
  return result;
}
