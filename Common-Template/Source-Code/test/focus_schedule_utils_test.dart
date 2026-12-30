import 'package:calendar_craft/models/calendar_event.dart';
import 'package:calendar_craft/models/focus_time.dart';
import 'package:calendar_craft/models/meeting_slot.dart';
import 'package:calendar_craft/utils/calendar_utils.dart';
import 'package:calendar_craft/utils/focus_schedule_utils.dart';
import 'package:flutter_test/flutter_test.dart';

EventOccurrence _occ(
  DateTime start,
  DateTime end, {
  String? id,
  String categoryId = 'work',
  bool allDay = false,
}) {
  final event = CalendarEvent(
    id:
        id ??
        'event_${start.microsecondsSinceEpoch}_${end.microsecondsSinceEpoch}_'
            '$categoryId',
    title: allDay ? 'All day' : 'Busy',
    start: start,
    end: end,
    allDay: allDay,
    categoryId: categoryId,
    createdAt: start,
    updatedAt: start,
  );
  return EventOccurrence(event: event, start: start, end: end);
}

bool _overlaps(
  DateTime aStart,
  DateTime aEnd,
  DateTime bStart,
  DateTime bEnd,
) => aStart.isBefore(bEnd) && bStart.isBefore(aEnd);

void main() {
  group('FocusPreferences', () {
    test('defaults describe four morning 90-minute focus blocks', () {
      const prefs = FocusPreferences.defaults;
      expect(prefs.blockMinutes, 90);
      expect(prefs.blocksPerWeek, 4);
      expect(prefs.dayStartHour, 9);
      expect(prefs.dayEndHour, 17);
      expect(prefs.weekdaysOnly, isTrue);
      expect(prefs.bufferMinutes, 15);
      expect(prefs.timeOfDay, MeetingTimeOfDay.morning);
    });

    test('builds a seven-day focus availability query', () {
      final query = FocusPreferences.defaults.toQuery();
      expect(query.durationMinutes, 90);
      expect(query.daysAhead, 7);
      expect(query.dayStartMinutes, 9 * 60);
      expect(query.dayEndMinutes, 17 * 60);
      expect(query.weekdaysOnly, isTrue);
      expect(query.stepMinutes, 15);
      expect(query.bufferMinutes, 15);
      expect(query.timeOfDay, MeetingTimeOfDay.morning);

      const custom = FocusPreferences(
        blockMinutes: 45,
        dayStartHour: 10,
        dayEndHour: 16,
        weekdaysOnly: false,
        bufferMinutes: 0,
        timeOfDay: MeetingTimeOfDay.afternoon,
      );
      final customQuery = custom.toQuery();
      expect(customQuery.durationMinutes, 45);
      expect(customQuery.daysAhead, 7);
      expect(customQuery.dayStartMinutes, 10 * 60);
      expect(customQuery.dayEndMinutes, 16 * 60);
      expect(customQuery.weekdaysOnly, isFalse);
      expect(customQuery.bufferMinutes, 0);
      expect(customQuery.timeOfDay, MeetingTimeOfDay.afternoon);
    });

    test('round-trips through JSON and sanitizes invalid values', () {
      const custom = FocusPreferences(
        blockMinutes: 60,
        blocksPerWeek: 3,
        dayStartHour: 10,
        dayEndHour: 16,
        weekdaysOnly: false,
        bufferMinutes: 30,
        timeOfDay: MeetingTimeOfDay.afternoon,
      );
      final restored = FocusPreferences.fromJson(custom.toJson());
      expect(restored, custom);
      expect(restored.hashCode, custom.hashCode);
      expect(restored.copyWith(blockMinutes: 45).blockMinutes, 45);
      expect(restored.copyWith(blockMinutes: 45).blocksPerWeek, 3);

      expect(FocusPreferences.fromJson(const {}), FocusPreferences.defaults);

      final sanitized = FocusPreferences.fromJson({
        'blockMinutes': 30,
        'blocksPerWeek': 9,
        'dayStartHour': 15,
        'dayEndHour': 12,
        'weekdaysOnly': 'yes',
        'bufferMinutes': 45,
        'timeOfDay': 'midnight',
      });
      expect(sanitized, FocusPreferences.defaults);

      // A window shorter than the chosen block length is reset to 9–17 while
      // the otherwise valid block length is kept.
      final tooShort = FocusPreferences.fromJson({
        'blockMinutes': 120,
        'dayStartHour': 9,
        'dayEndHour': 10,
      });
      expect(
        tooShort,
        const FocusPreferences(
          blockMinutes: 120,
          blocksPerWeek: 4,
          dayStartHour: 9,
          dayEndHour: 17,
          weekdaysOnly: true,
          bufferMinutes: 15,
          timeOfDay: MeetingTimeOfDay.morning,
        ),
      );

      // Valid choices outside the defaults are preserved.
      final preserved = FocusPreferences.fromJson({
        'blockMinutes': 45,
        'blocksPerWeek': 5,
        'dayStartHour': 6,
        'dayEndHour': 23,
        'weekdaysOnly': false,
        'bufferMinutes': 0,
        'timeOfDay': 'afternoon',
      });
      expect(
        preserved,
        const FocusPreferences(
          blockMinutes: 45,
          blocksPerWeek: 5,
          dayStartHour: 6,
          dayEndHour: 23,
          weekdaysOnly: false,
          bufferMinutes: 0,
          timeOfDay: MeetingTimeOfDay.afternoon,
        ),
      );
    });

    test('fitFocusWindow only expands windows that are too short', () {
      const valid = FocusPreferences(
        blockMinutes: 60,
        dayStartHour: 9,
        dayEndHour: 12,
      );
      expect(fitFocusWindow(valid), same(valid));

      final expandedEnd = fitFocusWindow(
        const FocusPreferences(
          blockMinutes: 90,
          dayStartHour: 15,
          dayEndHour: 16,
        ),
      );
      expect(expandedEnd.dayStartHour, 15);
      expect(expandedEnd.dayEndHour, 17);

      final clampedEnd = fitFocusWindow(
        const FocusPreferences(
          blockMinutes: 120,
          dayStartHour: 21,
          dayEndHour: 22,
        ),
      );
      expect(clampedEnd.dayStartHour, 21);
      expect(clampedEnd.dayEndHour, 23);
    });
  });

  group('focus helpers', () {
    test('build deterministic ids and readable block lengths', () {
      expect(
        focusBlockId(DateTime(2026, 1, 5, 9, 30)),
        'focus_block_20260105_0930',
      );
      expect(
        focusBlockId(DateTime(2026, 12, 29, 14, 5)),
        'focus_block_20261229_1405',
      );
      expect(
        focusBlockId(DateTime(2026, 12, 29, 14, 5)),
        focusBlockId(DateTime(2026, 12, 29, 14, 5)),
      );
      expect(focusBlockLengthLabel(45), '45 min');
      expect(focusBlockLengthLabel(60), '1 hour');
      expect(focusBlockLengthLabel(90), '90 min');
      expect(focusBlockLengthLabel(120), '2 hours');
    });

    test('counts only timed focus occurrences that touch the window', () {
      final count = countFocusBlocks(
        occurrences: [
          _occ(
            DateTime(2026, 12, 29, 9),
            DateTime(2026, 12, 29, 10),
            categoryId: focusCategoryId,
          ),
          _occ(
            DateTime(2026, 12, 29, 14),
            DateTime(2026, 12, 29, 15),
            categoryId: 'work',
          ),
          _occ(
            DateTime(2026, 12, 29),
            DateTime(2026, 12, 30),
            categoryId: focusCategoryId,
            allDay: true,
          ),
          _occ(
            DateTime(2026, 12, 30, 9),
            DateTime(2026, 12, 30, 10),
            categoryId: focusCategoryId,
          ),
          _occ(
            DateTime(2026, 12, 28, 23),
            DateTime(2026, 12, 29),
            categoryId: focusCategoryId,
          ),
          _occ(
            DateTime(2026, 12, 28, 23),
            DateTime(2026, 12, 29, 1),
            categoryId: focusCategoryId,
          ),
          _occ(
            DateTime(2026, 12, 29, 11),
            DateTime(2026, 12, 29, 11),
            categoryId: focusCategoryId,
          ),
        ],
        rangeStart: DateTime(2026, 12, 29),
        rangeEnd: DateTime(2026, 12, 30),
      );
      expect(count, 2);
    });
  });

  group('planFocusSchedule', () {
    test('spreads default blocks across free weekdays in the morning', () {
      final now = DateTime(2026, 12, 29, 10, 15);
      final plan = planFocusSchedule(now: now, occurrences: const []);

      expect(plan.existingBlocks, 0);
      expect(plan.targetBlocks, 4);
      expect(plan.remaining, 4);
      expect(plan.isComplete, isFalse);
      expect(plan.suggestions, hasLength(4));

      final days = plan.suggestions
          .map((suggestion) => dateOnly(suggestion.slot.start))
          .toSet();
      expect(days, {
        DateTime(2026, 12, 29),
        DateTime(2026, 12, 30),
        DateTime(2026, 12, 31),
        DateTime(2027, 1, 1),
      });

      for (final suggestion in plan.suggestions) {
        final slot = suggestion.slot;
        expect(slot.duration, const Duration(minutes: 90));
        expect(slot.start.isBefore(now), isFalse);
        expect(slot.start.hour, greaterThanOrEqualTo(9));
        expect(
          slot.end.isAfter(
            DateTime(slot.end.year, slot.end.month, slot.end.day, 17),
          ),
          isFalse,
        );
        expect(slot.start.weekday, lessThanOrEqualTo(DateTime.friday));
        final midpoint = slot.start.add(const Duration(minutes: 45));
        expect(midpoint.hour, lessThan(12));
        expect(suggestion.reason, contains('·'));
        expect(suggestion.score, greaterThan(0));
      }
      // Suggestions arrive in chronological order and never overlap.
      for (var i = 0; i < plan.suggestions.length; i++) {
        if (i > 0) {
          expect(
            plan.suggestions[i].slot.start.isBefore(
              plan.suggestions[i - 1].slot.end,
            ),
            isFalse,
          );
        }
        for (var j = i + 1; j < plan.suggestions.length; j++) {
          expect(
            _overlaps(
              plan.suggestions[i].slot.start,
              plan.suggestions[i].slot.end,
              plan.suggestions[j].slot.start,
              plan.suggestions[j].slot.end,
            ),
            isFalse,
          );
        }
      }
    });

    test('counts existing focus events toward the goal and skips them', () {
      final occurrences = [
        _occ(
          DateTime(2026, 12, 30, 9),
          DateTime(2026, 12, 30, 11),
          categoryId: focusCategoryId,
        ),
        _occ(
          DateTime(2027, 1, 2, 11, 30),
          DateTime(2027, 1, 2, 13, 30),
          categoryId: focusCategoryId,
        ),
        // Non-focus and all-day events do not count toward the goal.
        _occ(DateTime(2026, 12, 31, 10), DateTime(2026, 12, 31, 12)),
        _occ(
          DateTime(2027, 1, 1),
          DateTime(2027, 1, 2),
          categoryId: focusCategoryId,
          allDay: true,
        ),
      ];
      final now = DateTime(2026, 12, 29, 10, 15);
      final plan = planFocusSchedule(now: now, occurrences: occurrences);

      expect(plan.existingBlocks, 2);
      expect(plan.targetBlocks, 4);
      expect(plan.remaining, 2);
      expect(plan.isComplete, isFalse);
      expect(plan.suggestions, hasLength(2));
      for (final suggestion in plan.suggestions) {
        for (final occurrence in occurrences) {
          expect(
            _overlaps(
              suggestion.slot.start,
              suggestion.slot.end,
              occurrence.start,
              occurrence.end,
            ),
            isFalse,
          );
        }
      }

      final complete = planFocusSchedule(
        now: now,
        occurrences: occurrences,
        preferences: const FocusPreferences(blocksPerWeek: 2),
      );
      expect(complete.existingBlocks, 2);
      expect(complete.targetBlocks, 2);
      expect(complete.remaining, 0);
      expect(complete.isComplete, isTrue);
      expect(complete.hasSuggestions, isFalse);
      expect(complete.suggestions, isEmpty);
    });

    test('honours buffers and lets all-day events block only their day', () {
      final now = DateTime(2026, 12, 29, 6);
      final occurrences = <EventOccurrence>[
        // Every day except Thursday is fully booked.
        for (final day in [
          DateTime(2026, 12, 29),
          DateTime(2026, 12, 30),
          DateTime(2027, 1, 1),
          DateTime(2027, 1, 2),
          DateTime(2027, 1, 3),
          DateTime(2027, 1, 4),
        ])
          _occ(day, addDays(day, 1), allDay: true),
        _occ(DateTime(2026, 12, 31, 10), DateTime(2026, 12, 31, 11)),
        _occ(DateTime(2026, 12, 31, 12), DateTime(2026, 12, 31, 17)),
      ];
      const base = FocusPreferences(
        blockMinutes: 60,
        blocksPerWeek: 1,
        dayStartHour: 9,
        dayEndHour: 17,
        bufferMinutes: 0,
        timeOfDay: MeetingTimeOfDay.any,
      );

      final withoutBuffer = planFocusSchedule(
        now: now,
        occurrences: occurrences,
        preferences: base,
      );
      expect(withoutBuffer.suggestions, hasLength(1));
      expect(
        withoutBuffer.suggestions.single.slot.start,
        DateTime(2026, 12, 31, 11),
      );
      expect(
        withoutBuffer.suggestions.single.slot.end,
        DateTime(2026, 12, 31, 12),
      );

      // A 30-minute buffer pads both busy blocks so nothing fits Thursday.
      final withBuffer = planFocusSchedule(
        now: now,
        occurrences: occurrences,
        preferences: base.copyWith(bufferMinutes: 30),
      );
      expect(withBuffer.suggestions, isEmpty);
    });

    test('weekdaysOnly decides whether weekends can be used', () {
      final now = DateTime(2027, 1, 1, 8); // Friday
      const base = FocusPreferences(
        blockMinutes: 60,
        blocksPerWeek: 5,
        dayStartHour: 9,
        dayEndHour: 17,
        bufferMinutes: 0,
        timeOfDay: MeetingTimeOfDay.any,
      );
      final weekdays = planFocusSchedule(
        now: now,
        occurrences: const [],
        preferences: base,
      );
      expect(weekdays.suggestions, hasLength(5));
      for (final suggestion in weekdays.suggestions) {
        expect(
          suggestion.slot.start.weekday,
          lessThanOrEqualTo(DateTime.friday),
        );
      }
      final weekdayDays = weekdays.suggestions
          .map((suggestion) => dateOnly(suggestion.slot.start))
          .toSet();
      expect(
        weekdayDays.any((day) => day.weekday >= DateTime.saturday),
        isFalse,
      );

      final withWeekend = planFocusSchedule(
        now: now,
        occurrences: const [],
        preferences: base.copyWith(weekdaysOnly: false),
      );
      expect(withWeekend.suggestions, hasLength(5));
      final weekendDays = withWeekend.suggestions
          .map((suggestion) => dateOnly(suggestion.slot.start))
          .toSet();
      expect(
        weekendDays.where((day) => day.weekday >= DateTime.saturday),
        isNotEmpty,
      );
    });

    test('stacks spaced blocks on the same day only when days are scarce', () {
      final now = DateTime(2026, 12, 29, 6); // Tuesday
      final occurrences = <EventOccurrence>[
        for (final day in [
          DateTime(2026, 12, 30),
          DateTime(2026, 12, 31),
          DateTime(2027, 1, 1),
          DateTime(2027, 1, 2),
          DateTime(2027, 1, 3),
          DateTime(2027, 1, 4),
        ])
          _occ(day, addDays(day, 1), allDay: true),
      ];
      final plan = planFocusSchedule(
        now: now,
        occurrences: occurrences,
        preferences: const FocusPreferences(
          blockMinutes: 60,
          blocksPerWeek: 3,
          bufferMinutes: 15,
          timeOfDay: MeetingTimeOfDay.any,
        ),
      );

      expect(plan.suggestions, hasLength(3));
      for (final suggestion in plan.suggestions) {
        expect(dateOnly(suggestion.slot.start), DateTime(2026, 12, 29));
        expect(suggestion.slot.duration, const Duration(minutes: 60));
      }
      for (var i = 1; i < plan.suggestions.length; i++) {
        final previous = plan.suggestions[i - 1].slot;
        final current = plan.suggestions[i].slot;
        expect(
          current.start.difference(previous.end).inMinutes,
          greaterThanOrEqualTo(30),
        );
      }
    });

    test(
      'time-of-day preference shifts blocks toward morning or afternoon',
      () {
        final now = DateTime(2026, 12, 29, 6); // Tuesday
        const base = FocusPreferences(
          blockMinutes: 60,
          blocksPerWeek: 4,
          bufferMinutes: 0,
        );

        List<FocusBlockSuggestion> run(MeetingTimeOfDay timeOfDay) =>
            planFocusSchedule(
              now: now,
              occurrences: const [],
              preferences: base.copyWith(timeOfDay: timeOfDay),
            ).suggestions;

        final any = run(MeetingTimeOfDay.any);
        final morning = run(MeetingTimeOfDay.morning);
        final afternoon = run(MeetingTimeOfDay.afternoon);
        expect(any, hasLength(4));
        expect(morning, hasLength(4));
        expect(afternoon, hasLength(4));

        expect(any.first.slot.start, DateTime(2026, 12, 29, 10));
        expect(morning.first.slot.start, DateTime(2026, 12, 29, 10));
        expect(afternoon.first.slot.start, DateTime(2026, 12, 29, 14));
        for (final suggestion in morning) {
          final midpoint = suggestion.slot.start.add(
            const Duration(minutes: 30),
          );
          expect(midpoint.hour, lessThan(12));
        }
        for (final suggestion in afternoon) {
          expect(suggestion.slot.start.hour, greaterThanOrEqualTo(13));
        }
      },
    );

    test('returns an empty plan when no clear block fits', () {
      final now = DateTime(2026, 12, 29, 10, 15);
      final occurrences = <EventOccurrence>[
        for (var offset = 0; offset < 7; offset++)
          _occ(
            addDays(DateTime(2026, 12, 29), offset),
            addDays(DateTime(2026, 12, 29), offset + 1),
            allDay: true,
          ),
      ];
      final plan = planFocusSchedule(now: now, occurrences: occurrences);
      expect(plan.existingBlocks, 0);
      expect(plan.suggestions, isEmpty);
      expect(plan.hasSuggestions, isFalse);
      expect(plan.isComplete, isFalse);
      expect(plan.remaining, 4);
    });
  });
}
