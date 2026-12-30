import 'package:calendar_craft/models/calendar_event.dart';
import 'package:calendar_craft/models/meeting_slot.dart';
import 'package:calendar_craft/utils/meeting_slot_utils.dart';
import 'package:flutter_test/flutter_test.dart';

EventOccurrence _occ(DateTime start, DateTime end, {String title = 'Busy'}) {
  final event = CalendarEvent(
    id: 'event_${start.microsecondsSinceEpoch}',
    title: title,
    start: start,
    end: end,
    categoryId: 'work',
    createdAt: start,
    updatedAt: start,
  );
  return EventOccurrence(event: event, start: start, end: end);
}

void main() {
  group('findAvailableMeetingSlots', () {
    test(
      'rounds past now, avoids conflicts and allows back-to-back meetings',
      () {
        final now = DateTime(2026, 12, 29, 10, 20);
        final slots = findAvailableMeetingSlots(
          now: now,
          occurrences: [
            _occ(DateTime(2026, 12, 29, 11), DateTime(2026, 12, 29, 11, 30)),
          ],
          query: const MeetingSlotQuery(
            durationMinutes: 30,
            daysAhead: 1,
            dayStartMinutes: 9 * 60,
            dayEndMinutes: 12 * 60,
          ),
        );

        expect(slots, [
          MeetingSlot(
            start: DateTime(2026, 12, 29, 10, 30),
            end: DateTime(2026, 12, 29, 11),
          ),
          MeetingSlot(
            start: DateTime(2026, 12, 29, 11, 30),
            end: DateTime(2026, 12, 29, 12),
          ),
        ]);
      },
    );

    test('a slot at the current minute is allowed and overlaps are strict', () {
      final slots = findAvailableMeetingSlots(
        now: DateTime(2026, 12, 29, 10, 15),
        occurrences: [
          _occ(DateTime(2026, 12, 29, 11), DateTime(2026, 12, 29, 11, 30)),
        ],
        query: const MeetingSlotQuery(
          durationMinutes: 30,
          daysAhead: 1,
          dayStartMinutes: 9 * 60,
          dayEndMinutes: 12 * 60,
        ),
      );

      // 10:15 sharp is still bookable; 10:30 ends as the busy block starts.
      expect(slots.first.start, DateTime(2026, 12, 29, 10, 15));
      expect(
        slots.map((slot) => slot.start),
        contains(DateTime(2026, 12, 29, 10, 30)),
      );
      // A meeting can start right when the busy block ends at 11:30.
      expect(
        slots.map((slot) => slot.start),
        contains(DateTime(2026, 12, 29, 11, 30)),
      );
      // 10:45–11:15 and 11:15–11:45 would overlap the 11:00–11:30 block.
      expect(
        slots.map((slot) => slot.start),
        isNot(contains(DateTime(2026, 12, 29, 10, 45))),
      );
      expect(
        slots.map((slot) => slot.start),
        isNot(contains(DateTime(2026, 12, 29, 11, 15))),
      );
      for (final slot in slots) {
        expect(slot.duration, const Duration(minutes: 30));
      }
    });

    test('respects working hours, duration and the weekday switch', () {
      final now = DateTime(2026, 12, 29, 9); // Tuesday
      const base = MeetingSlotQuery(
        durationMinutes: 60,
        daysAhead: 7,
        dayStartMinutes: 9 * 60,
        dayEndMinutes: 11 * 60,
        stepMinutes: 60,
      );

      final weekdays = findAvailableMeetingSlots(
        now: now,
        occurrences: const [],
        query: base,
      );
      // 5 weekdays × (9:00, 10:00).
      expect(weekdays, hasLength(10));
      expect(
        weekdays.every((slot) => slot.day.weekday <= DateTime.friday),
        isTrue,
      );
      expect(weekdays.map((slot) => slot.start.hour).toSet(), {9, 10});

      final allWeek = findAvailableMeetingSlots(
        now: now,
        occurrences: const [],
        query: base.copyWith(weekdaysOnly: false),
      );
      expect(allWeek, hasLength(14));
      expect(
        allWeek.any((slot) => slot.start.weekday == DateTime.saturday),
        isTrue,
      );
      expect(
        allWeek.any((slot) => slot.start.weekday == DateTime.sunday),
        isTrue,
      );

      // With the clock at 10:30 and a 30-minute meeting only 10:30–11:00 fits.
      final endOfWindow = findAvailableMeetingSlots(
        now: DateTime(2026, 12, 29, 10, 30),
        occurrences: const [],
        query: base.copyWith(
          durationMinutes: 30,
          daysAhead: 1,
          stepMinutes: 15,
        ),
      );
      expect(endOfWindow, hasLength(1));
      expect(endOfWindow.single.start, DateTime(2026, 12, 29, 10, 30));
      expect(endOfWindow.single.end, DateTime(2026, 12, 29, 11));
    });

    test(
      'buffer keeps breathing room around timed events, not all-day ones',
      () {
        final now = DateTime(2026, 12, 29, 6);
        final timed = [
          _occ(DateTime(2026, 12, 29, 9), DateTime(2026, 12, 29, 10)),
          _occ(DateTime(2026, 12, 29, 11), DateTime(2026, 12, 29, 11, 30)),
        ];
        const base = MeetingSlotQuery(
          durationMinutes: 30,
          daysAhead: 1,
          dayStartMinutes: 9 * 60,
          dayEndMinutes: 13 * 60,
        );

        final tight = findAvailableMeetingSlots(
          now: now,
          occurrences: timed,
          query: base,
        );
        expect(tight.first.start, DateTime(2026, 12, 29, 10));
        // Back-to-back with the 11:00 block is still free without a buffer.
        expect(
          tight.map((slot) => slot.start),
          contains(DateTime(2026, 12, 29, 10, 30)),
        );

        final buffered = findAvailableMeetingSlots(
          now: now,
          occurrences: timed,
          query: base.copyWith(bufferMinutes: 15),
        );
        // 15 minutes on either side of both blocks leaves 10:15 and 11:45 as
        // the first clear edges.
        expect(buffered.first.start, DateTime(2026, 12, 29, 10, 15));
        expect(
          buffered.map((slot) => slot.start),
          contains(DateTime(2026, 12, 29, 11, 45)),
        );
        expect(
          buffered.map((slot) => slot.start),
          isNot(contains(DateTime(2026, 12, 29, 10))),
        );
        expect(
          buffered.map((slot) => slot.start),
          isNot(contains(DateTime(2026, 12, 29, 10, 30))),
        );

        final roomy = findAvailableMeetingSlots(
          now: now,
          occurrences: timed,
          query: base.copyWith(bufferMinutes: 30),
        );
        // The two 30-minute buffers meet at 10:30–12:00, so noon is the first
        // slot that still fits.
        expect(roomy.first.start, DateTime(2026, 12, 29, 12));
        expect(
          roomy.map((slot) => slot.start),
          isNot(contains(DateTime(2026, 12, 29, 10, 30))),
        );

        // An all-day event blocks its own day without reserving buffer on the
        // following morning.
        final allDayStart = DateTime(2026, 12, 30);
        final allDayEvent = CalendarEvent(
          id: 'all_day',
          title: 'Winter getaway',
          start: allDayStart,
          end: DateTime(2026, 12, 31),
          allDay: true,
          categoryId: 'work',
          createdAt: allDayStart,
          updatedAt: allDayStart,
        );
        final nextMorning = findAvailableMeetingSlots(
          now: now,
          occurrences: [
            EventOccurrence(
              event: allDayEvent,
              start: allDayStart,
              end: DateTime(2026, 12, 31),
            ),
          ],
          query: const MeetingSlotQuery(
            durationMinutes: 30,
            daysAhead: 3,
            dayStartMinutes: 0,
            dayEndMinutes: 60,
            stepMinutes: 60,
            bufferMinutes: 30,
          ),
        );
        expect(nextMorning.map((slot) => slot.start), [DateTime(2026, 12, 31)]);
      },
    );

    test('all-day and multi-day events block every slot they cover', () {
      final slots = findAvailableMeetingSlots(
        now: DateTime(2026, 12, 29, 8),
        occurrences: [
          _occ(
            DateTime(2026, 12, 30),
            DateTime(2027, 1, 1),
            title: 'Winter getaway',
          ),
        ],
        query: const MeetingSlotQuery(
          durationMinutes: 30,
          daysAhead: 4, // Tue 29 Dec through Fri 1 Jan.
          dayStartMinutes: 9 * 60,
          dayEndMinutes: 10 * 60,
          stepMinutes: 60,
        ),
      );

      expect(slots.map((slot) => slot.start), [
        DateTime(2026, 12, 29, 9),
        DateTime(2027, 1, 1, 9),
      ]);
    });

    test('returns nothing for impossible or invalid windows', () {
      final now = DateTime(2026, 12, 29, 9);
      const base = MeetingSlotQuery(
        durationMinutes: 60,
        daysAhead: 1,
        dayStartMinutes: 9 * 60,
        dayEndMinutes: 10 * 60,
        stepMinutes: 60,
      );

      List<MeetingSlot> run(MeetingSlotQuery query) =>
          findAvailableMeetingSlots(
            now: now,
            occurrences: const [],
            query: query,
          );

      expect(run(base.copyWith(durationMinutes: 0)), isEmpty);
      expect(run(base.copyWith(daysAhead: 0)), isEmpty);
      // A 60-minute meeting cannot fit into a 30-minute window.
      expect(run(base.copyWith(dayEndMinutes: 9 * 60 + 30)), isEmpty);
      // Out-of-range hours are clamped instead of throwing.
      expect(
        run(base.copyWith(dayStartMinutes: -60, dayEndMinutes: 2000)),
        isNotEmpty,
      );
    });
  });

  group('suggestMeetingSlots', () {
    test(
      'ranks buffered mid-morning and afternoon slots and keeps picks apart',
      () {
        final now = DateTime(2026, 12, 29, 6); // Tuesday
        final occurrences = [
          _occ(DateTime(2026, 12, 29, 9), DateTime(2026, 12, 29, 10)),
          _occ(DateTime(2026, 12, 29, 12), DateTime(2026, 12, 29, 14)),
          _occ(DateTime(2026, 12, 29, 15), DateTime(2026, 12, 29, 15, 30)),
        ];
        final suggestions = suggestMeetingSlots(
          now: now,
          occurrences: occurrences,
          query: const MeetingSlotQuery(
            durationMinutes: 30,
            daysAhead: 1,
            dayStartMinutes: 8 * 60,
            dayEndMinutes: 18 * 60,
          ),
        );

        // 11:00 has a 60-minute cushion on both sides and starts on the hour.
        // Picks stay at least 90 minutes apart so adjacent quarter-hour slots
        // are not repeated; 15:30 still catches the afternoon band.
        expect(suggestions.map((item) => item.slot.start), [
          DateTime(2026, 12, 29, 11),
          DateTime(2026, 12, 29, 14),
          DateTime(2026, 12, 29, 15, 30),
        ]);
        expect(
          suggestions.first.reason,
          'Mid-morning · breathing room before & after',
        );
        // Safer than 10:00, which is back-to-back with the 9–10 block.
        expect(
          suggestions.map((item) => item.slot.start),
          isNot(contains(DateTime(2026, 12, 29, 10))),
        );
        expect(suggestions.first.score, greaterThan(suggestions.last.score));
        for (var i = 0; i < suggestions.length; i++) {
          expect(suggestions[i].slot.duration, const Duration(minutes: 30));
          for (var j = i + 1; j < suggestions.length; j++) {
            expect(
              suggestions[j].slot.start
                  .difference(suggestions[i].slot.start)
                  .inMinutes
                  .abs(),
              greaterThanOrEqualTo(90),
            );
          }
        }
      },
    );

    test('time-of-day preference shapes the suggested slots', () {
      final now = DateTime(2026, 12, 29, 6);
      const base = MeetingSlotQuery(
        durationMinutes: 30,
        daysAhead: 1,
        dayStartMinutes: 8 * 60,
        dayEndMinutes: 18 * 60,
      );
      List<MeetingSuggestion> run(MeetingTimeOfDay timeOfDay) =>
          suggestMeetingSlots(
            now: now,
            occurrences: const [],
            query: base.copyWith(timeOfDay: timeOfDay),
          );

      final any = run(MeetingTimeOfDay.any);
      final morning = run(MeetingTimeOfDay.morning);
      final afternoon = run(MeetingTimeOfDay.afternoon);
      expect(any, hasLength(3));
      expect(morning, hasLength(3));
      expect(afternoon, hasLength(3));
      expect(any.first.slot.start, DateTime(2026, 12, 29, 10));

      expect(morning.first.slot.start, DateTime(2026, 12, 29, 10));
      expect(
        morning.every((item) {
          final midpoint = item.slot.start.add(
            Duration(milliseconds: item.slot.duration.inMilliseconds ~/ 2),
          );
          return midpoint.hour < 12;
        }),
        isTrue,
      );

      // Afternoon seekers jump straight to the afternoon even though the
      // morning is completely free.
      expect(afternoon.first.slot.start, DateTime(2026, 12, 29, 14));
      expect(
        afternoon.every(
          (item) => !item.slot.start.isBefore(DateTime(2026, 12, 29, 13)),
        ),
        isTrue,
      );
      expect(
        afternoon.map((item) => item.slot.start),
        isNot(equals(morning.map((item) => item.slot.start))),
      );
    });

    test('prefers sooner days and handles limits and empty results', () {
      final now = DateTime(2026, 12, 29, 6);
      const query = MeetingSlotQuery(
        durationMinutes: 30,
        daysAhead: 3,
        dayStartMinutes: 9 * 60,
        dayEndMinutes: 17 * 60,
      );
      final suggestions = suggestMeetingSlots(
        now: now,
        occurrences: const [],
        query: query,
      );
      expect(suggestions, isNotEmpty);
      // Identical free days: today outranks later days.
      expect(
        suggestions.every((item) => item.slot.day == DateTime(2026, 12, 29)),
        isTrue,
      );

      final limited = suggestMeetingSlots(
        now: now,
        occurrences: const [],
        query: query,
        limit: 1,
      );
      expect(limited, hasLength(1));
      expect(limited.single.slot, suggestions.first.slot);

      expect(
        suggestMeetingSlots(
          now: now,
          occurrences: const [],
          query: query,
          limit: 0,
        ),
        isEmpty,
      );
      expect(
        suggestMeetingSlots(
          now: now,
          occurrences: const [],
          query: query.copyWith(dayEndMinutes: 9 * 60 + 15),
        ),
        isEmpty,
      );
    });
  });

  group('MeetingPreferences', () {
    test('round-trips through JSON and builds a matching query', () {
      const preferences = MeetingPreferences(
        durationMinutes: 45,
        daysAhead: 14,
        dayStartHour: 10,
        dayEndHour: 16,
        weekdaysOnly: false,
        bufferMinutes: 15,
        timeOfDay: MeetingTimeOfDay.afternoon,
      );

      final restored = MeetingPreferences.fromJson(preferences.toJson());
      expect(restored, preferences);
      expect(restored.hashCode, preferences.hashCode);

      final query = restored.toQuery(
        includeLocal: false,
        connectionIds: const {'connection_1'},
      );
      expect(query.durationMinutes, 45);
      expect(query.daysAhead, 14);
      expect(query.dayStartMinutes, 10 * 60);
      expect(query.dayEndMinutes, 16 * 60);
      expect(query.weekdaysOnly, isFalse);
      expect(query.bufferMinutes, 15);
      expect(query.timeOfDay, MeetingTimeOfDay.afternoon);
      expect(query.includeLocal, isFalse);
      expect(query.connectionIds, {'connection_1'});
    });

    test('legacy and invalid stored values fall back safely', () {
      expect(
        MeetingPreferences.fromJson(const {}),
        MeetingPreferences.defaults,
      );
      final sanitized = MeetingPreferences.fromJson({
        'durationMinutes': 99,
        'daysAhead': 3,
        'dayStartHour': 14,
        'dayEndHour': 12,
        'weekdaysOnly': 'yes',
        'bufferMinutes': 45,
        'timeOfDay': 'midnight',
      });
      expect(
        sanitized,
        const MeetingPreferences(
          durationMinutes: 30,
          daysAhead: 7,
          dayStartHour: 9,
          dayEndHour: 17,
          weekdaysOnly: true,
          bufferMinutes: 0,
          timeOfDay: MeetingTimeOfDay.any,
        ),
      );
    });
  });
}
