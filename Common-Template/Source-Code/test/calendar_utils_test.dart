import 'package:calendar_craft/models/calendar_event.dart';
import 'package:calendar_craft/utils/calendar_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CalendarEvent _event({
  String id = 'e',
  String title = 'Event',
  required DateTime start,
  required DateTime end,
  bool allDay = false,
  Recurrence recurrence = Recurrence.none,
}) {
  final stamp = DateTime(2026, 1, 1);
  return CalendarEvent(
    id: id,
    title: title,
    start: start,
    end: end,
    allDay: allDay,
    categoryId: 'work',
    recurrence: recurrence,
    createdAt: stamp,
    updatedAt: stamp,
  );
}

void main() {
  group('date helpers', () {
    test('addMonths clamps to the last valid day', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2024, 1, 31), 1), DateTime(2024, 2, 29));
      expect(addMonths(DateTime(2026, 3, 31), -1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2026, 12, 15), 1), DateTime(2027, 1, 15));
      expect(addMonths(DateTime(2026, 1, 15), -1), DateTime(2025, 12, 15));
    });

    test('startOfWeek honours Monday and Sunday week starts', () {
      final thursday = DateTime(2026, 12, 31, 14, 30);
      expect(startOfWeek(thursday, DateTime.monday), DateTime(2026, 12, 28));
      expect(startOfWeek(thursday, DateTime.sunday), DateTime(2026, 12, 27));
      // Sunday itself: Monday-start week begins the previous Monday.
      final sunday = DateTime(2027, 1, 3);
      expect(startOfWeek(sunday, DateTime.monday), DateTime(2026, 12, 28));
      expect(startOfWeek(sunday, DateTime.sunday), DateTime(2027, 1, 3));
    });

    test('monthGridDays always returns six full weeks', () {
      for (final startsOn in [DateTime.monday, DateTime.sunday]) {
        final days = monthGridDays(DateTime(2026, 2), startsOn);
        expect(days, hasLength(42));
        expect(days.first.weekday, startsOn);
        expect(days.every((day) => day.hour == 0 && day.minute == 0), isTrue);
        expect(days.where((day) => isSameMonth(day, DateTime(2026, 2))), hasLength(28));
        // Consecutive days with no gaps or duplicates.
        for (var i = 1; i < days.length; i++) {
          expect(days[i].difference(days[i - 1]).inDays, 1);
        }
      }
    });

    test('weekDays returns the seven days from the configured week start', () {
      final mondayWeek = weekDays(DateTime(2026, 12, 31), DateTime.monday);
      expect(mondayWeek.first, DateTime(2026, 12, 28));
      expect(mondayWeek.last, DateTime(2027, 1, 3));
      expect(mondayWeek, hasLength(7));

      final sundayWeek = weekDays(DateTime(2026, 12, 31), DateTime.sunday);
      expect(sundayWeek.first, DateTime(2026, 12, 27));
      expect(sundayWeek.last, DateTime(2027, 1, 2));
    });

    test('date only, day and month comparisons ignore time', () {
      final a = DateTime(2026, 12, 29, 23, 59);
      final b = DateTime(2026, 12, 29, 0, 1);
      expect(dateOnly(a), DateTime(2026, 12, 29));
      expect(isSameDay(a, b), isTrue);
      expect(isSameMonth(DateTime(2026, 12, 1), DateTime(2026, 12, 31)), isTrue);
      expect(isSameMonth(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), isFalse);
      expect(dateKey(DateTime(2026, 2, 3)), '2026-02-03');
    });
  });

  group('formatting', () {
    test('formats times in 12 and 24 hour styles', () {
      expect(formatTimeOfDay(const TimeOfDay(hour: 0, minute: 0)), '12:00 AM');
      expect(formatTimeOfDay(const TimeOfDay(hour: 9, minute: 5)), '9:05 AM');
      expect(formatTimeOfDay(const TimeOfDay(hour: 12, minute: 30)), '12:30 PM');
      expect(formatTimeOfDay(const TimeOfDay(hour: 13, minute: 5), use24Hour: true), '13:05');
      expect(formatTimeOfDay(const TimeOfDay(hour: 0, minute: 0), use24Hour: true), '00:00');

      expect(formatHourLabel(0), '12 AM');
      expect(formatHourLabel(12), '12 PM');
      expect(formatHourLabel(13), '1 PM');
      expect(formatHourLabel(13, use24Hour: true), '13:00');
    });

    test('formats time ranges and all-day labels', () {
      expect(
        formatTimeRange(DateTime(2026, 12, 29, 9), DateTime(2026, 12, 29, 10, 30)),
        '9:00 AM – 10:30 AM',
      );
      expect(
        formatTimeRange(DateTime(2026, 12, 29, 23), DateTime(2026, 12, 30, 1)),
        '11:00 PM – Wed 30 Dec',
      );
      expect(
        formatTimeRange(
          DateTime(2026, 12, 29, 14),
          DateTime(2026, 12, 29, 15),
          use24Hour: true,
        ),
        '14:00 – 15:00',
      );

      final singleDay = EventOccurrence(
        event: _event(
          start: DateTime(2026, 12, 29),
          end: DateTime(2026, 12, 30),
          allDay: true,
        ),
        start: DateTime(2026, 12, 29),
        end: DateTime(2026, 12, 30),
      );
      final multiDay = EventOccurrence(
        event: _event(
          start: DateTime(2026, 12, 29),
          end: DateTime(2027, 1, 1),
          allDay: true,
        ),
        start: DateTime(2026, 12, 29),
        end: DateTime(2027, 1, 1),
      );
      expect(formatEventTime(singleDay), 'All day');
      expect(formatEventTime(multiDay), 'All day · 3 days');
    });

    test('formats durations and reminders', () {
      expect(formatDurationCompact(const Duration(minutes: 45)), '45m');
      expect(formatDurationCompact(const Duration(hours: 2)), '2h');
      expect(formatDurationCompact(const Duration(hours: 2, minutes: 15)), '2h 15m');
      expect(formatDurationCompact(Duration.zero), '0m');

      expect(reminderLabel(null), 'No reminder');
      expect(reminderLabel(0), 'At start time');
      expect(reminderLabel(10), '10 minutes before');
      expect(reminderLabel(1440), '1 day before');
      expect(reminderLabel(45), '45 minutes before');
    });
  });

  group('recurrence expansion', () {
    test('non-recurring events overlap the range correctly', () {
      final event = _event(
        start: DateTime(2026, 12, 29, 10),
        end: DateTime(2026, 12, 29, 11),
      );
      expect(
        expandEvent(event, DateTime(2026, 12, 29), DateTime(2026, 12, 30)),
        hasLength(1),
      );
      expect(
        expandEvent(event, DateTime(2026, 12, 30), DateTime(2026, 12, 31)),
        isEmpty,
      );
      // Touching edges do not count as overlap.
      expect(
        expandEvent(event, DateTime(2026, 12, 29, 11), DateTime(2026, 12, 30)),
        isEmpty,
      );
      // Invalid ranges are ignored.
      expect(
        expandEvent(
          _event(start: DateTime(2026, 12, 29, 11), end: DateTime(2026, 12, 29, 11)),
          DateTime(2026, 12, 29),
          DateTime(2026, 12, 30),
        ),
        isEmpty,
      );
    });

    test('weekly recurrence keeps weekday, time and duration', () {
      final event = _event(
        start: DateTime(2026, 12, 28, 9, 30),
        end: DateTime(2026, 12, 28, 10),
        recurrence: Recurrence.weekly,
      );
      final occurrences = expandEvent(
        event,
        DateTime(2027, 1, 4),
        DateTime(2027, 1, 25),
      );
      expect(
        occurrences.map((item) => item.start).toList(),
        [
          DateTime(2027, 1, 4, 9, 30),
          DateTime(2027, 1, 11, 9, 30),
          DateTime(2027, 1, 18, 9, 30),
        ],
      );
      expect(occurrences.every((item) => item.duration == const Duration(minutes: 30)), isTrue);
    });

    test('monthly and yearly recurrence clamp short months', () {
      final monthly = _event(
        start: DateTime(2026, 1, 31, 18),
        end: DateTime(2026, 1, 31, 19),
        recurrence: Recurrence.monthly,
      );
      final monthlyOccurrences = expandEvent(
        monthly,
        DateTime(2026, 1, 1),
        DateTime(2026, 5, 1),
      );
      expect(
        monthlyOccurrences.map((item) => item.start).toList(),
        [
          DateTime(2026, 1, 31, 18),
          DateTime(2026, 2, 28, 18),
          DateTime(2026, 3, 31, 18),
          DateTime(2026, 4, 30, 18),
        ],
      );

      final yearly = _event(
        start: DateTime(2024, 2, 29, 8),
        end: DateTime(2024, 2, 29, 9),
        recurrence: Recurrence.yearly,
      );
      final yearlyOccurrences = expandEvent(
        yearly,
        DateTime(2025, 1, 1),
        DateTime(2028, 1, 1),
      );
      expect(
        yearlyOccurrences.map((item) => item.start).toList(),
        [
          DateTime(2025, 2, 28, 8),
          DateTime(2026, 2, 28, 8),
          DateTime(2027, 2, 28, 8),
        ],
      );
    });

    test('multi-day all-day series preserve their length in every occurrence', () {
      final event = _event(
        id: 'retreat',
        start: DateTime(2026, 12, 28),
        end: DateTime(2026, 12, 30),
        allDay: true,
        recurrence: Recurrence.weekly,
      );
      final occurrences = expandEvent(
        event,
        DateTime(2026, 12, 28),
        DateTime(2027, 1, 12),
      );
      expect(occurrences, hasLength(3));
      for (final occurrence in occurrences) {
        expect(occurrence.start.weekday, DateTime.monday);
        expect(occurrence.duration, const Duration(days: 2));
      }
    });

    test('nextOccurrenceOf finds the next future instance', () {
      final weekly = _event(
        start: DateTime(2026, 12, 7, 9),
        end: DateTime(2026, 12, 7, 10),
        recurrence: Recurrence.weekly,
      );
      final next = nextOccurrenceOf(weekly, DateTime(2026, 12, 29));
      expect(next, isNotNull);
      expect(next!.start, DateTime(2027, 1, 4, 9));

      final once = _event(
        start: DateTime(2026, 12, 1, 9),
        end: DateTime(2026, 12, 1, 10),
      );
      expect(nextOccurrenceOf(once, DateTime(2026, 12, 29))!.start, DateTime(2026, 12, 1, 9));
    });

    test('all-day events sort before timed events', () {
      final allDay = EventOccurrence(
        event: _event(
          id: 'a',
          start: DateTime(2026, 12, 29),
          end: DateTime(2026, 12, 30),
          allDay: true,
        ),
        start: DateTime(2026, 12, 29),
        end: DateTime(2026, 12, 30),
      );
      final morning = EventOccurrence(
        event: _event(
          id: 'b',
          start: DateTime(2026, 12, 29, 8),
          end: DateTime(2026, 12, 29, 9),
        ),
        start: DateTime(2026, 12, 29, 8),
        end: DateTime(2026, 12, 29, 9),
      );
      final afternoon = EventOccurrence(
        event: _event(
          id: 'c',
          start: DateTime(2026, 12, 29, 15),
          end: DateTime(2026, 12, 29, 16),
        ),
        start: DateTime(2026, 12, 29, 15),
        end: DateTime(2026, 12, 29, 16),
      );
      final sorted = [morning, afternoon, allDay]..sort(compareOccurrences);
      expect(sorted.map((item) => item.event.id), ['a', 'b', 'c']);
    });
  });

  group('timeline layout', () {
    test('overlapping events share the column and reuse freed space', () {
      final a = EventOccurrence(
        event: _event(id: 'a', start: DateTime(2026, 12, 29, 9), end: DateTime(2026, 12, 29, 10)),
        start: DateTime(2026, 12, 29, 9),
        end: DateTime(2026, 12, 29, 10),
      );
      final b = EventOccurrence(
        event: _event(id: 'b', start: DateTime(2026, 12, 29, 9, 30), end: DateTime(2026, 12, 29, 10, 30)),
        start: DateTime(2026, 12, 29, 9, 30),
        end: DateTime(2026, 12, 29, 10, 30),
      );
      final c = EventOccurrence(
        event: _event(id: 'c', start: DateTime(2026, 12, 29, 10, 15), end: DateTime(2026, 12, 29, 11)),
        start: DateTime(2026, 12, 29, 10, 15),
        end: DateTime(2026, 12, 29, 11),
      );
      final layouts = layoutTimedEvents([a, b, c], DateTime(2026, 12, 29));
      final byId = {for (final layout in layouts) layout.occurrence.event.id: layout};

      expect(layouts, hasLength(3));
      expect(byId['a']!.column, 0);
      expect(byId['a']!.columnCount, 2);
      expect(byId['b']!.column, 1);
      expect(byId['b']!.columnCount, 2);
      // "c" starts after "a" ends, so it can reuse the first column.
      expect(byId['c']!.column, 0);
      expect(byId['c']!.columnCount, 2);
    });

    test('separate clusters are laid out independently', () {
      final morningA = EventOccurrence(
        event: _event(id: 'a', start: DateTime(2026, 12, 29, 9), end: DateTime(2026, 12, 29, 10)),
        start: DateTime(2026, 12, 29, 9),
        end: DateTime(2026, 12, 29, 10),
      );
      final morningB = EventOccurrence(
        event: _event(id: 'b', start: DateTime(2026, 12, 29, 9, 30), end: DateTime(2026, 12, 29, 10, 30)),
        start: DateTime(2026, 12, 29, 9, 30),
        end: DateTime(2026, 12, 29, 10, 30),
      );
      final lunch = EventOccurrence(
        event: _event(id: 'lunch', start: DateTime(2026, 12, 29, 12), end: DateTime(2026, 12, 29, 13)),
        start: DateTime(2026, 12, 29, 12),
        end: DateTime(2026, 12, 29, 13),
      );
      final layouts = layoutTimedEvents(
        [lunch, morningB, morningA],
        DateTime(2026, 12, 29),
      );
      final byId = {for (final layout in layouts) layout.occurrence.event.id: layout};

      expect(byId['a']!.columnCount, 2);
      expect(byId['b']!.columnCount, 2);
      expect(byId['lunch']!.column, 0);
      expect(byId['lunch']!.columnCount, 1);
    });

    test('all-day events are skipped and multi-day events are clamped', () {
      final allDay = EventOccurrence(
        event: _event(
          id: 'all_day',
          start: DateTime(2026, 12, 29),
          end: DateTime(2026, 12, 30),
          allDay: true,
        ),
        start: DateTime(2026, 12, 29),
        end: DateTime(2026, 12, 30),
      );
      final overnight = EventOccurrence(
        event: _event(
          id: 'overnight',
          start: DateTime(2026, 12, 28, 23),
          end: DateTime(2026, 12, 29, 1),
        ),
        start: DateTime(2026, 12, 28, 23),
        end: DateTime(2026, 12, 29, 1),
      );
      final otherDay = EventOccurrence(
        event: _event(
          id: 'tomorrow',
          start: DateTime(2026, 12, 30, 9),
          end: DateTime(2026, 12, 30, 10),
        ),
        start: DateTime(2026, 12, 30, 9),
        end: DateTime(2026, 12, 30, 10),
      );

      final layouts = layoutTimedEvents(
        [allDay, overnight, otherDay],
        DateTime(2026, 12, 29),
      );
      expect(layouts.map((layout) => layout.occurrence.event.id), ['overnight']);
      expect(layouts.single.column, 0);
      expect(layouts.single.columnCount, 1);
    });
  });
}
