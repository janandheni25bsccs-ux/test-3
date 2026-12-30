import 'dart:convert';

import 'package:calendar_craft/data/calendar_storage.dart';
import 'package:calendar_craft/models/calendar_category.dart';
import 'package:calendar_craft/models/calendar_connection.dart';
import 'package:calendar_craft/models/calendar_event.dart';
import 'package:calendar_craft/models/calendar_view_mode.dart';
import 'package:calendar_craft/models/focus_time.dart';
import 'package:calendar_craft/models/meeting_slot.dart';
import 'package:calendar_craft/state/calendar_controller.dart';
import 'package:calendar_craft/utils/calendar_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final DateTime _now = DateTime(2026, 12, 29, 10, 15);

CalendarEvent _event({
  String id = 'event_1',
  String title = 'Deep work',
  DateTime? start,
  DateTime? end,
  String categoryId = 'focus',
  bool allDay = false,
  Recurrence recurrence = Recurrence.none,
  String description = '',
  String location = '',
  int? reminderMinutes,
  String? connectionId,
}) {
  final startTime = start ?? DateTime(2026, 12, 29, 14);
  final endTime = end ?? startTime.add(const Duration(hours: 1));
  return CalendarEvent(
    id: id,
    title: title,
    description: description,
    location: location,
    start: startTime,
    end: endTime,
    allDay: allDay,
    categoryId: categoryId,
    recurrence: recurrence,
    reminderMinutes: reminderMinutes,
    connectionId: connectionId,
    createdAt: _now,
    updatedAt: _now,
  );
}

InMemoryCalendarStorage _emptyStorage({List<CalendarEvent> events = const []}) {
  final payload = <String, dynamic>{
    'version': CalendarController.storageVersion,
    'categories': CalendarCategory.defaults
        .map((category) => category.toJson())
        .toList(),
    'events': events.map((event) => event.toJson()).toList(),
    'preferences': const CalendarPreferences(weekStartsOn: DateTime.monday)
        .toJson(),
  };
  return InMemoryCalendarStorage(jsonEncode(payload));
}

Future<CalendarController> _loaded(CalendarStorage storage) async {
  final controller = CalendarController(storage: storage, clock: () => _now);
  await controller.load();
  return controller;
}

void main() {
  group('loading and seeding', () {
    test('seeds demo data on first launch and writes it to storage', () async {
      final storage = InMemoryCalendarStorage();
      final controller = await _loaded(storage);

      expect(controller.isLoaded, isTrue);
      expect(controller.categories, hasLength(5));
      expect(controller.events, isNotEmpty);
      expect(controller.viewMode, CalendarViewMode.month);
      expect(controller.today, DateTime(2026, 12, 29));
      expect(controller.selectedDate, DateTime(2026, 12, 29));
      expect(storage.data, isNotNull);

      // The seeded sample should cover the current week so the app feels
      // alive the moment it opens.
      final thisWeek = controller.occurrencesForWeek(controller.today);
      expect(thisWeek, isNotEmpty);
      expect(
        thisWeek.any((item) => item.event.id == 'seed_product_sync'),
        isTrue,
      );
      expect(
        thisWeek.any((item) => item.event.id == 'seed_maya_birthday'),
        isTrue,
      );
    });

    test('falls back to seed data when saved state is corrupt', () async {
      final storage = InMemoryCalendarStorage('{not valid json');
      final controller = await _loaded(storage);

      expect(controller.events, isNotEmpty);
      expect(controller.categories, hasLength(5));
      // The bad payload is replaced by a clean, valid snapshot.
      expect(() => jsonDecode(storage.data!), returnsNormally);
    });

    test(
      'replaces unknown category references with a valid calendar',
      () async {
        final storage = InMemoryCalendarStorage(
          jsonEncode({
            'version': 1,
            'categories': CalendarCategory.defaults
                .map((category) => category.toJson())
                .toList(),
            'events': [_event(categoryId: 'missing_calendar').toJson()],
            'preferences': const CalendarPreferences().toJson(),
          }),
        );
        final controller = await _loaded(storage);

        expect(controller.events.single.categoryId, 'work');
      },
    );
  });

  group('event CRUD and persistence', () {
    test('adds, updates, deletes and round-trips an event', () async {
      final storage = _emptyStorage();
      final controller = await _loaded(storage);
      expect(controller.events, isEmpty);

      final event = _event(
        id: 'evt_1',
        title: 'Deep work',
        start: DateTime(2026, 12, 29, 14),
        end: DateTime(2026, 12, 29, 15, 30),
        location: 'Focus room',
        description: 'Ship the planner.',
        reminderMinutes: 30,
      );
      controller.addEvent(event);
      expect(controller.events, hasLength(1));
      expect(controller.selectedDateOccurrences, hasLength(1));
      expect(controller.selectedDateOccurrences.single.event.id, 'evt_1');

      controller.updateEvent(
        event.copyWith(
          title: 'Deep work — revised',
          updatedAt: DateTime(2026, 12, 29, 10, 20),
        ),
      );
      expect(controller.eventById('evt_1')!.title, 'Deep work — revised');
      await controller.flush();

      final restored = await _loaded(storage);
      final saved = restored.eventById('evt_1')!;
      expect(saved.title, 'Deep work — revised');
      expect(saved.start, DateTime(2026, 12, 29, 14));
      expect(saved.end, DateTime(2026, 12, 29, 15, 30));
      expect(saved.location, 'Focus room');
      expect(saved.description, 'Ship the planner.');
      expect(saved.reminderMinutes, 30);
      expect(saved.categoryId, 'focus');

      restored.deleteEvent('evt_1');
      expect(restored.events, isEmpty);
      await restored.flush();

      final afterDelete = await _loaded(storage);
      expect(afterDelete.events, isEmpty);
    });

    test('adding the same id replaces the previous event', () async {
      final controller = await _loaded(_emptyStorage());
      controller.addEvent(_event(id: 'same', title: 'First'));
      controller.addEvent(_event(id: 'same', title: 'Second'));
      expect(controller.events, hasLength(1));
      expect(controller.events.single.title, 'Second');
    });

    test('deleting an unknown id does not notify listeners', () async {
      final controller = await _loaded(_emptyStorage());
      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.deleteEvent('missing');
      expect(notifications, 0);
    });

    test('generates unique ids for new records', () async {
      final controller = await _loaded(_emptyStorage());
      final ids = {for (var i = 0; i < 10; i++) controller.newId('event')};
      expect(ids, hasLength(10));
      expect(ids.every((id) => id.startsWith('event_')), isTrue);
    });
  });

  group('occurrences, recurrence and filters', () {
    test('expands recurring events across the requested range', () async {
      final daily = _event(
        id: 'daily',
        title: 'Daily standup',
        start: DateTime(2026, 12, 28, 9),
        end: DateTime(2026, 12, 28, 9, 30),
        recurrence: Recurrence.daily,
      );
      final controller = await _loaded(_emptyStorage(events: [daily]));

      final range = controller.occurrencesForRange(
        DateTime(2026, 12, 29),
        DateTime(2027, 1, 1),
      );
      expect(range, hasLength(3));
      expect(range.map((item) => item.start).toList(), [
        DateTime(2026, 12, 29, 9),
        DateTime(2026, 12, 30, 9),
        DateTime(2026, 12, 31, 9),
      ]);
      expect(range.every((item) => item.event.id == 'daily'), isTrue);
    });

    test('multi-day all-day events appear on every day they cover', () async {
      final trip = _event(
        id: 'trip',
        title: 'Winter getaway',
        start: DateTime(2026, 12, 30),
        end: DateTime(2027, 1, 2),
        allDay: true,
        categoryId: 'personal',
      );
      final controller = await _loaded(_emptyStorage(events: [trip]));

      expect(controller.occurrencesForDay(DateTime(2026, 12, 29)), isEmpty);
      expect(
        controller.occurrencesForDay(DateTime(2026, 12, 30)),
        hasLength(1),
      );
      expect(
        controller.occurrencesForDay(DateTime(2026, 12, 31)),
        hasLength(1),
      );
      expect(controller.occurrencesForDay(DateTime(2027, 1, 1)), hasLength(1));
      expect(controller.occurrencesForDay(DateTime(2027, 1, 2)), isEmpty);
    });

    test('category filters hide and restore occurrences', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(id: 'focus_1', title: 'Deep work', categoryId: 'focus'),
            _event(
              id: 'work_1',
              title: 'Product sync',
              start: DateTime(2026, 12, 29, 10),
              categoryId: 'work',
            ),
          ],
        ),
      );

      expect(controller.selectedDateOccurrences, hasLength(2));
      controller.toggleCategory('focus');
      expect(controller.isCategoryVisible('focus'), isFalse);
      expect(controller.hiddenCategoryIds, {'focus'});
      expect(controller.selectedDateOccurrences.map((item) => item.event.id), [
        'work_1',
      ]);

      // Raw data still exists when filters are ignored.
      expect(
        controller.occurrencesForDay(
          controller.today,
          respectCategoryFilters: false,
        ),
        hasLength(2),
      );

      controller.showAllCategories();
      expect(controller.hiddenCategoryIds, isEmpty);
      expect(controller.selectedDateOccurrences, hasLength(2));

      // Unknown ids are ignored.
      controller.toggleCategory('does_not_exist');
      expect(controller.hiddenCategoryIds, isEmpty);
    });

    test('search matches title, place, notes and calendar name', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(
              id: 'deep',
              title: 'Deep work',
              description: 'Roadmap drafting',
              categoryId: 'focus',
            ),
            _event(
              id: 'yoga',
              title: 'Yoga flow',
              location: 'Willow Studio',
              start: DateTime(2026, 12, 30, 18, 30),
              categoryId: 'health',
            ),
          ],
        ),
      );

      expect(controller.search(''), isEmpty);
      expect(controller.search('   '), isEmpty);
      expect(controller.search('deep').single.event.id, 'deep');
      expect(controller.search('roadmap').single.event.id, 'deep');
      expect(controller.search('willow').single.event.id, 'yoga');
      expect(controller.search('health').single.event.id, 'yoga');
      expect(controller.search('nothing here'), isEmpty);

      final hit = controller.search('yoga').single;
      expect(hit.occurrence.start, DateTime(2026, 12, 30, 18, 30));
    });

    test('agenda lists upcoming events in chronological order', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(
              id: 'later',
              title: 'Later',
              start: DateTime(2027, 1, 5, 9),
              end: DateTime(2027, 1, 5, 10),
            ),
            _event(
              id: 'past',
              title: 'Past',
              start: DateTime(2026, 12, 20, 9),
              end: DateTime(2026, 12, 20, 10),
            ),
            _event(
              id: 'today',
              title: 'Today',
              start: DateTime(2026, 12, 29, 16),
              end: DateTime(2026, 12, 29, 17),
            ),
          ],
        ),
      );

      final agenda = controller.agendaOccurrences();
      expect(agenda.map((item) => item.event.id), ['today', 'later']);
    });

    test(
      'upcomingAfter starts after the given day, or from today when past',
      () async {
        final controller = await _loaded(
          _emptyStorage(
            events: [
              _event(
                id: 'today',
                title: 'Today',
                start: DateTime(2026, 12, 29, 16),
                end: DateTime(2026, 12, 29, 17),
              ),
              _event(
                id: 'tomorrow',
                title: 'Tomorrow',
                start: DateTime(2026, 12, 30, 9),
                end: DateTime(2026, 12, 30, 10),
              ),
              _event(
                id: 'next_week',
                title: 'Next week',
                start: DateTime(2027, 1, 5, 9),
                end: DateTime(2027, 1, 5, 10),
              ),
            ],
          ),
        );

        expect(
          controller
              .upcomingAfter(DateTime(2026, 12, 29))
              .map((o) => o.event.id),
          ['tomorrow', 'next_week'],
        );
        expect(
          controller
              .upcomingAfter(DateTime(2026, 12, 1), limit: 1)
              .map((o) => o.event.id),
          ['today'],
        );
        expect(
          controller.upcomingAfter(DateTime(2026, 12, 29), limit: 1),
          hasLength(1),
        );
      },
    );
  });

  group('navigation', () {
    test('month navigation clamps to the last day of shorter months', () async {
      final controller = await _loaded(_emptyStorage());
      controller.goToDate(DateTime(2027, 1, 31));
      expect(controller.anchorDate, DateTime(2027, 1, 31));

      controller.next();
      expect(controller.anchorDate, DateTime(2027, 2, 28));
      expect(controller.selectedDate, DateTime(2027, 2, 28));

      controller.previous();
      expect(controller.anchorDate, DateTime(2027, 1, 28));

      controller.goToToday();
      expect(controller.anchorDate, DateTime(2026, 12, 29));
      expect(controller.selectedDate, DateTime(2026, 12, 29));
    });

    test(
      'view switches carry the selected day and agenda resets to today',
      () async {
        final controller = await _loaded(_emptyStorage());
        controller.selectDate(DateTime(2026, 12, 31));
        expect(controller.anchorDate, DateTime(2026, 12, 29));

        controller.setViewMode(CalendarViewMode.week);
        expect(controller.viewMode, CalendarViewMode.week);
        expect(controller.anchorDate, DateTime(2026, 12, 31));

        controller.next();
        expect(controller.anchorDate, DateTime(2027, 1, 7));
        expect(controller.selectedDate, DateTime(2027, 1, 7));

        controller.previous();
        expect(controller.anchorDate, DateTime(2026, 12, 31));

        controller.setViewMode(CalendarViewMode.day);
        expect(controller.anchorDate, DateTime(2026, 12, 31));
        controller.previous();
        expect(controller.anchorDate, DateTime(2026, 12, 30));
        expect(controller.selectedDate, DateTime(2026, 12, 30));

        controller.setViewMode(CalendarViewMode.agenda);
        expect(controller.anchorDate, DateTime(2026, 12, 29));
        expect(controller.selectedDate, DateTime(2026, 12, 29));
        controller.next();
        controller.previous();
        expect(controller.anchorDate, DateTime(2026, 12, 29));
      },
    );

    test('selectDate normalizes time and can sync the anchor', () async {
      final controller = await _loaded(_emptyStorage());
      controller.selectDate(DateTime(2027, 2, 14, 23, 59));
      expect(controller.selectedDate, DateTime(2027, 2, 14));
      expect(controller.anchorDate, DateTime(2026, 12, 29));

      controller.selectDate(DateTime(2027, 3, 2, 8), syncAnchor: true);
      expect(controller.anchorDate, DateTime(2027, 3, 2));

      controller.goToDate(DateTime(2027, 4, 9, 12, 30));
      expect(controller.anchorDate, DateTime(2027, 4, 9));
      expect(controller.selectedDate, DateTime(2027, 4, 9));
    });

    test('date navigation does not write to storage', () async {
      final storage = _emptyStorage();
      final controller = await _loaded(storage);
      final before = storage.data;

      controller.next();
      controller.selectDate(DateTime(2026, 12, 31));
      controller.goToToday();
      await controller.flush();

      expect(storage.data, before);
    });
  });

  group('preferences', () {
    test('theme, week start, time format, filters and view persist', () async {
      final storage = _emptyStorage();
      final controller = await _loaded(storage);

      controller.setThemeMode(ThemeMode.dark);
      controller.setWeekStartsOn(DateTime.sunday);
      controller.setUse24Hour(true);
      controller.toggleCategory('work');
      controller.setViewMode(CalendarViewMode.week);
      await controller.flush();

      final restored = await _loaded(storage);
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.weekStartsOn, DateTime.sunday);
      expect(restored.use24Hour, isTrue);
      expect(restored.hiddenCategoryIds, {'work'});
      expect(restored.viewMode, CalendarViewMode.week);
      // Dates always reopen on today rather than a stale browsing position.
      expect(restored.anchorDate, DateTime(2026, 12, 29));
    });

    test(
      'meeting preferences persist, sanitize and survive a demo reset',
      () async {
        final storage = _emptyStorage();
        final controller = await _loaded(storage);
        expect(controller.meetingPreferences, MeetingPreferences.defaults);

        const custom = MeetingPreferences(
          durationMinutes: 45,
          daysAhead: 14,
          dayStartHour: 10,
          dayEndHour: 16,
          weekdaysOnly: false,
          bufferMinutes: 15,
          timeOfDay: MeetingTimeOfDay.afternoon,
        );
        controller.setMeetingPreferences(custom);
        await controller.flush();
        expect(controller.meetingPreferences, custom);

        final restored = await _loaded(storage);
        expect(restored.meetingPreferences, custom);

        // Invalid combinations are normalized instead of persisting broken
        // windows or unsupported choices.
        restored.setMeetingPreferences(
          const MeetingPreferences(dayStartHour: 14, dayEndHour: 12),
        );
        expect(restored.meetingPreferences, MeetingPreferences.defaults);

        restored.setMeetingPreferences(custom);
        restored.resetDemoData();
        expect(restored.meetingPreferences, custom);
      },
    );

    test(
      'legacy state without meeting preferences opens with defaults',
      () async {
        final storage = InMemoryCalendarStorage(
          jsonEncode({
            'version': 1,
            'categories': CalendarCategory.defaults
                .map((category) => category.toJson())
                .toList(),
            'events': const <Map<String, dynamic>>[],
            'preferences': {'themeModeName': 'dark', 'weekStartsOn': 0},
          }),
        );
        final controller = await _loaded(storage);
        expect(controller.meetingPreferences, MeetingPreferences.defaults);
        expect(controller.focusPreferences, FocusPreferences.defaults);
        expect(controller.themeMode, ThemeMode.dark);
      },
    );

    test(
      'focus preferences persist, sanitize and survive a demo reset',
      () async {
        final storage = _emptyStorage();
        final controller = await _loaded(storage);
        expect(controller.focusPreferences, FocusPreferences.defaults);

        const custom = FocusPreferences(
          blockMinutes: 60,
          blocksPerWeek: 3,
          dayStartHour: 10,
          dayEndHour: 16,
          weekdaysOnly: false,
          bufferMinutes: 30,
          timeOfDay: MeetingTimeOfDay.afternoon,
        );
        controller.setFocusPreferences(custom);
        await controller.flush();
        expect(controller.focusPreferences, custom);

        final restored = await _loaded(storage);
        expect(restored.focusPreferences, custom);

        // Broken windows are normalized instead of being stored as-is.
        restored.setFocusPreferences(
          const FocusPreferences(dayStartHour: 16, dayEndHour: 10),
        );
        expect(restored.focusPreferences, FocusPreferences.defaults);

        restored.setFocusPreferences(
          const FocusPreferences(
            blockMinutes: 120,
            dayStartHour: 9,
            dayEndHour: 10,
          ),
        );
        expect(
          restored.focusPreferences,
          const FocusPreferences(blockMinutes: 120),
        );

        restored.setFocusPreferences(custom);
        restored.resetDemoData();
        expect(restored.focusPreferences, custom);
        expect(restored.meetingPreferences, MeetingPreferences.defaults);
      },
    );

    test('toggleColorScheme flips between light and dark', () async {
      final controller = await _loaded(_emptyStorage());
      controller.setThemeMode(ThemeMode.light);
      controller.toggleColorScheme(false);
      expect(controller.themeMode, ThemeMode.dark);
      controller.toggleColorScheme(true);
      expect(controller.themeMode, ThemeMode.light);
    });

    test('week start normalizes to Monday or Sunday', () async {
      final controller = await _loaded(_emptyStorage());
      controller.setWeekStartsOn(DateTime.wednesday);
      expect(controller.weekStartsOn, DateTime.monday);
      controller.setWeekStartsOn(DateTime.sunday);
      expect(controller.weekStartsOn, DateTime.sunday);
    });

    test(
      'resetDemoData restores sample events but keeps preferences',
      () async {
        final storage = _emptyStorage();
        final controller = await _loaded(storage);
        controller.setThemeMode(ThemeMode.dark);
        controller.setWeekStartsOn(DateTime.sunday);
        controller.setUse24Hour(true);
        controller.setViewMode(CalendarViewMode.day);

        controller.resetDemoData();
        expect(
          controller.events.any((event) => event.id == 'seed_product_sync'),
          isTrue,
        );
        expect(controller.categories, hasLength(5));
        expect(controller.viewMode, CalendarViewMode.month);
        expect(controller.themeMode, ThemeMode.dark);
        expect(controller.weekStartsOn, DateTime.sunday);
        expect(controller.use24Hour, isTrue);
      },
    );
  });

  group('connected calendars', () {
    test(
      'connects multiple accounts and persists connections and events',
      () async {
        final storage = _emptyStorage();
        final controller = await _loaded(storage);

        final work = controller.connectCalendar(
          provider: CalendarProvider.google,
          name: 'Work Google',
          account: 'casey@studio.com',
          colorValue: CalendarProvider.google.defaultColorValue,
        );
        final outlook = controller.connectCalendar(
          provider: CalendarProvider.outlook,
          name: 'Client Outlook',
          account: 'casey@outlook.com',
          colorValue: CalendarProvider.outlook.defaultColorValue,
        );
        final personal = controller.connectCalendar(
          provider: CalendarProvider.google,
          name: 'Personal Google',
          account: 'casey@gmail.com',
          colorValue: 0xFF14A38B,
        );
        expect(work, isNotNull);
        expect(outlook, isNotNull);
        expect(personal, isNotNull);
        expect(controller.connections, hasLength(3));
        expect(controller.connections.map((connection) => connection.name), [
          'Work Google',
          'Client Outlook',
          'Personal Google',
        ]);
        expect(controller.eventCountForConnection(work!.id), 3);
        expect(controller.eventCountForConnection(outlook!.id), 3);
        expect(
          controller.events.where((event) => event.connectionId == work.id),
          hasLength(3),
        );
        expect(
          controller.selectedDateOccurrences.any(
            (item) =>
                item.event.connectionId == work.id &&
                item.event.title == 'Roadmap review',
          ),
          isTrue,
        );

        // Same provider with a different account is fine; the same account is not.
        expect(
          controller.connectCalendar(
            provider: CalendarProvider.google,
            name: 'Duplicate',
            account: '  CASEY@studio.com ',
            colorValue: 0xFF000000,
          ),
          isNull,
        );
        expect(
          controller.connectCalendar(
            provider: CalendarProvider.outlook,
            name: '   ',
            account: 'someone@outlook.com',
            colorValue: 0xFF000000,
          ),
          isNull,
        );
        expect(
          controller.connectCalendar(
            provider: CalendarProvider.outlook,
            name: 'Missing account',
            account: '   ',
            colorValue: 0xFF000000,
          ),
          isNull,
        );
        expect(controller.connections, hasLength(3));

        await controller.flush();
        final restored = await _loaded(storage);
        expect(restored.connections, hasLength(3));
        expect(restored.connectionById(work.id)!.name, 'Work Google');
        expect(restored.connectionById(work.id)!.account, 'casey@studio.com');
        expect(
          restored.connectionById(work.id)!.provider,
          CalendarProvider.google,
        );
        expect(restored.connectionById(work.id)!.enabled, isTrue);
        expect(restored.eventCountForConnection(work.id), 3);
        expect(
          restored
              .connectionForEvent(
                restored.events.firstWhere(
                  (event) => event.connectionId == work.id,
                ),
              )!
              .id,
          work.id,
        );
      },
    );

    test('toggling a connection hides and restores its events', () async {
      final controller = await _loaded(_emptyStorage());
      final google = controller.connectCalendar(
        provider: CalendarProvider.google,
        name: 'Google Calendar',
        account: 'casey@gmail.com',
        colorValue: CalendarProvider.google.defaultColorValue,
      )!;
      final event = controller.events.firstWhere(
        (item) =>
            item.connectionId == google.id && item.title == 'Roadmap review',
      );

      expect(
        controller.selectedDateOccurrences.any(
          (item) => item.event.id == event.id,
        ),
        isTrue,
      );
      expect(controller.search('Roadmap review').single.event.id, event.id);

      expect(controller.toggleConnection(google.id), isTrue);
      expect(controller.connectionById(google.id)!.enabled, isFalse);
      expect(
        controller.selectedDateOccurrences.any(
          (item) => item.event.id == event.id,
        ),
        isFalse,
      );
      expect(controller.search('Roadmap review'), isEmpty);
      // Filtering only hides the events; raw data is kept for when it re-enables.
      expect(controller.eventById(event.id), isNotNull);

      expect(controller.toggleConnection(google.id), isTrue);
      expect(controller.connectionById(google.id)!.enabled, isTrue);
      expect(
        controller.selectedDateOccurrences.any(
          (item) => item.event.id == event.id,
        ),
        isTrue,
      );
      expect(controller.toggleConnection('missing'), isFalse);
    });

    test(
      'sync refreshes the timestamp and disconnect removes only its events',
      () async {
        var now = _now;
        final storage = InMemoryCalendarStorage(
          jsonEncode({
            'version': CalendarController.storageVersion,
            'categories': CalendarCategory.defaults
                .map((category) => category.toJson())
                .toList(),
            'events': [_event(id: 'local', title: 'Local event').toJson()],
            'preferences': const CalendarPreferences().toJson(),
          }),
        );
        final controller = CalendarController(
          storage: storage,
          clock: () => now,
        );
        await controller.load();

        final google = controller.connectCalendar(
          provider: CalendarProvider.google,
          name: 'Google Calendar',
          account: 'casey@gmail.com',
          colorValue: CalendarProvider.google.defaultColorValue,
        )!;
        final outlook = controller.connectCalendar(
          provider: CalendarProvider.outlook,
          name: 'Outlook',
          account: 'casey@outlook.com',
          colorValue: CalendarProvider.outlook.defaultColorValue,
        )!;
        final connectedAt = google.lastSyncedAt;
        now = now.add(const Duration(minutes: 12));
        expect(controller.syncConnection(google.id), isTrue);
        expect(controller.connectionById(google.id)!.lastSyncedAt, now);
        expect(
          controller.connectionById(google.id)!.lastSyncedAt,
          isNot(connectedAt),
        );
        expect(controller.syncConnection('missing'), isFalse);

        final removed = controller.disconnectCalendar(outlook.id);
        expect(removed, hasLength(3));
        expect(
          removed.every((event) => event.connectionId == outlook.id),
          isTrue,
        );
        expect(controller.connectionById(outlook.id), isNull);
        expect(
          controller.events.any((event) => event.connectionId == outlook.id),
          isFalse,
        );
        expect(controller.eventById('local'), isNotNull);
        expect(controller.connectionById(google.id), isNotNull);
        expect(controller.eventCountForConnection(google.id), 3);
        expect(controller.disconnectCalendar('missing'), isEmpty);

        await controller.flush();
        final restored = await _loaded(storage);
        expect(restored.connections.map((connection) => connection.id), [
          google.id,
        ]);
        expect(restored.events.any((event) => event.id == 'local'), isTrue);
        expect(
          restored.events.any((event) => event.connectionId == outlook.id),
          isFalse,
        );
      },
    );

    test(
      'events take their connection colour and showAll restores every calendar',
      () async {
        final controller = await _loaded(_emptyStorage());
        final local = _event(id: 'local_only', title: 'Local event');
        controller.addEvent(local);
        final google = controller.connectCalendar(
          provider: CalendarProvider.google,
          name: 'Google Calendar',
          account: 'casey@gmail.com',
          colorValue: CalendarProvider.google.defaultColorValue,
        )!;
        final outlook = controller.connectCalendar(
          provider: CalendarProvider.outlook,
          name: 'Outlook',
          account: 'casey@outlook.com',
          colorValue: CalendarProvider.outlook.defaultColorValue,
        )!;

        final googleEvent = controller.events.firstWhere(
          (event) => event.connectionId == google.id,
        );
        final outlookEvent = controller.events.firstWhere(
          (event) => event.connectionId == outlook.id,
        );
        expect(controller.colorForEvent(googleEvent), const Color(0xFF4285F4));
        expect(controller.colorForEvent(outlookEvent), const Color(0xFF0F6CBD));
        expect(
          controller.colorForEvent(local),
          controller.categoryById(local.categoryId).color,
        );
        expect(
          controller.iconForEvent(googleEvent),
          CalendarProvider.google.icon,
        );
        expect(
          controller.iconForEvent(local),
          controller.categoryById(local.categoryId).icon,
        );

        expect(controller.toggleConnection(google.id), isTrue);
        expect(controller.toggleConnection(outlook.id), isTrue);
        expect(controller.connections.every((item) => !item.enabled), isTrue);
        controller.showAllConnections();
        expect(controller.connections.every((item) => item.enabled), isTrue);

        // Calling it again when everything is already visible is a no-op.
        controller.showAllConnections();
        expect(controller.connections.every((item) => item.enabled), isTrue);
      },
    );

    test(
      'orphaned connection references become local events on load',
      () async {
        final orphan = _event(id: 'orphan', connectionId: 'gone');
        final storage = InMemoryCalendarStorage(
          jsonEncode({
            'version': 1,
            'categories': CalendarCategory.defaults
                .map((category) => category.toJson())
                .toList(),
            'events': [orphan.toJson()],
            'preferences': const CalendarPreferences().toJson(),
          }),
        );
        final controller = await _loaded(storage);
        expect(controller.connectionById('gone'), isNull);
        expect(controller.eventById('orphan')!.connectionId, isNull);
        expect(
          controller.selectedDateOccurrences.any(
            (item) => item.event.id == 'orphan',
          ),
          isTrue,
        );
      },
    );

    test('resetDemoData clears connected calendars and their events', () async {
      final controller = await _loaded(_emptyStorage());
      final google = controller.connectCalendar(
        provider: CalendarProvider.google,
        name: 'Google Calendar',
        account: 'casey@gmail.com',
        colorValue: CalendarProvider.google.defaultColorValue,
      )!;
      controller.resetDemoData();
      expect(controller.connections, isEmpty);
      expect(
        controller.events.any((event) => event.connectionId == google.id),
        isFalse,
      );
      expect(
        controller.events.any((event) => event.id == 'seed_product_sync'),
        isTrue,
      );
    });
  });

  group('meeting slots', () {
    test(
      'finds open slots around local events and ignores view filters',
      () async {
        final controller = await _loaded(
          _emptyStorage(
            events: [
              _event(
                id: 'local_block',
                title: 'Local block',
                start: DateTime(2026, 12, 29, 13),
                end: DateTime(2026, 12, 29, 13, 30),
                categoryId: 'work',
              ),
            ],
          ),
        );
        const query = MeetingSlotQuery(
          durationMinutes: 30,
          daysAhead: 1,
          dayStartMinutes: 13 * 60,
          dayEndMinutes: 17 * 60,
        );

        final slots = controller.findMeetingSlots(query);
        expect(slots.first.start, DateTime(2026, 12, 29, 13, 30));
        expect(slots.first.end, DateTime(2026, 12, 29, 14));
        expect(
          slots.any((slot) => slot.start == DateTime(2026, 12, 29, 13)),
          isFalse,
        );
        expect(
          slots.any((slot) => slot.start == DateTime(2026, 12, 29, 13, 15)),
          isFalse,
        );

        // Hiding the "work" category only changes the views, not availability.
        controller.toggleCategory('work');
        expect(
          controller.findMeetingSlots(query).first.start,
          DateTime(2026, 12, 29, 13, 30),
        );
      },
    );

    test('selected connected calendars block slots independently of view visibility', () async {
      final controller = await _loaded(_emptyStorage());
      final google = controller.connectCalendar(
        provider: CalendarProvider.google,
        name: 'Google Calendar',
        account: 'casey@gmail.com',
        colorValue: CalendarProvider.google.defaultColorValue,
      )!;
      final outlook = controller.connectCalendar(
        provider: CalendarProvider.outlook,
        name: 'Outlook',
        account: 'casey@outlook.com',
        colorValue: CalendarProvider.outlook.defaultColorValue,
      )!;
      const base = MeetingSlotQuery(
        durationMinutes: 30,
        daysAhead: 1,
        dayStartMinutes: 13 * 60,
        dayEndMinutes: 17 * 60,
      );

      // Google's Roadmap review is 13:00–13:45 today, Outlook's Client
      // check-in is 14:30–15:00, and nothing local blocks this window.
      final googleOnly = controller.findMeetingSlots(
        base.copyWith(connectionIds: {google.id}),
      );
      expect(googleOnly.first.start, DateTime(2026, 12, 29, 13, 45));
      expect(
        googleOnly.any((slot) => slot.start == DateTime(2026, 12, 29, 14, 30)),
        isTrue,
      );

      final outlookOnly = controller.findMeetingSlots(
        base.copyWith(includeLocal: false, connectionIds: {outlook.id}),
      );
      expect(outlookOnly.first.start, DateTime(2026, 12, 29, 13));
      expect(
        outlookOnly.any((slot) => slot.start == DateTime(2026, 12, 29, 14, 15)),
        isFalse,
      );
      expect(
        outlookOnly.any((slot) => slot.start == DateTime(2026, 12, 29, 14, 30)),
        isFalse,
      );
      expect(
        outlookOnly.any((slot) => slot.start == DateTime(2026, 12, 29, 14, 45)),
        isFalse,
      );
      expect(
        outlookOnly.any((slot) => slot.start == DateTime(2026, 12, 29, 15)),
        isTrue,
      );

      final noSources = controller.findMeetingSlots(
        base.copyWith(includeLocal: false),
      );
      expect(noSources.first.start, DateTime(2026, 12, 29, 13));
      expect(
        noSources.any((slot) => slot.start == DateTime(2026, 12, 29, 13, 45)),
        isTrue,
      );
      expect(
        noSources.any((slot) => slot.start == DateTime(2026, 12, 29, 14, 30)),
        isTrue,
      );

      // Muted connections are still considered when explicitly selected.
      controller.toggleConnection(google.id);
      final mutedButSelected = controller.findMeetingSlots(
        base.copyWith(includeLocal: false, connectionIds: {google.id}),
      );
      expect(mutedButSelected.first.start, DateTime(2026, 12, 29, 13, 45));
    });

    test('recurring and out-of-hours events shape the next days', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(
              id: 'daily_sync',
              title: 'Daily sync',
              start: DateTime(2026, 12, 29, 11),
              end: DateTime(2026, 12, 29, 11, 30),
              recurrence: Recurrence.daily,
            ),
            _event(
              id: 'late_block',
              title: 'Late block',
              start: DateTime(2026, 12, 29, 18),
              end: DateTime(2026, 12, 29, 19),
            ),
          ],
        ),
      );
      final slots = controller.findMeetingSlots(
        const MeetingSlotQuery(
          durationMinutes: 30,
          daysAhead: 2,
          dayStartMinutes: 11 * 60,
          dayEndMinutes: 12 * 60,
          stepMinutes: 30,
        ),
      );

      // The daily sync repeats on both days; the late block sits outside hours.
      expect(slots, [
        MeetingSlot(
          start: DateTime(2026, 12, 29, 11, 30),
          end: DateTime(2026, 12, 29, 12),
        ),
        MeetingSlot(
          start: DateTime(2026, 12, 30, 11, 30),
          end: DateTime(2026, 12, 30, 12),
        ),
      ]);
    });

    test('suggests ranked slots and follows selected sources', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(
              id: 'afternoon_block',
              title: 'Afternoon workshop',
              start: DateTime(2026, 12, 29, 14),
              end: DateTime(2026, 12, 29, 16),
            ),
          ],
        ),
      );
      const base = MeetingSlotQuery(
        durationMinutes: 30,
        daysAhead: 1,
        dayStartMinutes: 9 * 60,
        dayEndMinutes: 17 * 60,
      );

      final localOnly = controller.suggestedMeetingSlots(base);
      expect(localOnly, hasLength(3));
      expect(localOnly.map((item) => item.slot.start), [
        DateTime(2026, 12, 29, 11),
        DateTime(2026, 12, 29, 13),
        DateTime(2026, 12, 29, 16, 30),
      ]);
      // Suggestions use the meeting length and are not blocked by the event.
      for (final suggestion in localOnly) {
        expect(suggestion.slot.duration, const Duration(minutes: 30));
        expect(
          suggestion.slot.start.isBefore(DateTime(2026, 12, 29, 14)) ||
              !suggestion.slot.start.isBefore(DateTime(2026, 12, 29, 16)),
          isTrue,
        );
        expect(suggestion.reason, isNotEmpty);
      }
      expect(controller.suggestedMeetingSlots(base, 1), hasLength(1));
      expect(controller.suggestedMeetingSlots(base, 0), isEmpty);

      // Selecting Google adds its 13:00–13:45 Roadmap review, so the 13:00
      // suggestion disappears automatically.
      final google = controller.connectCalendar(
        provider: CalendarProvider.google,
        name: 'Google Calendar',
        account: 'casey@gmail.com',
        colorValue: CalendarProvider.google.defaultColorValue,
      )!;
      final withGoogle = controller.suggestedMeetingSlots(
        base.copyWith(connectionIds: {google.id}),
      );
      expect(withGoogle, hasLength(3));
      expect(
        withGoogle.map((item) => item.slot.start),
        isNot(contains(DateTime(2026, 12, 29, 13))),
      );
      expect(withGoogle.first.slot.start, DateTime(2026, 12, 29, 11));
      // Every suggestion stays out of the now-contiguous 13:00–16:00 block.
      for (final suggestion in withGoogle) {
        final endsBeforeBlock = !suggestion.slot.end.isAfter(
          DateTime(2026, 12, 29, 13),
        );
        final startsAfterBlock = !suggestion.slot.start.isBefore(
          DateTime(2026, 12, 29, 16),
        );
        expect(endsBeforeBlock || startsAfterBlock, isTrue);
      }
      expect(
        controller.suggestedMeetingSlots(base.copyWith(daysAhead: 0)),
        isEmpty,
      );
    });
  });

  group('focus scheduling', () {
    test('plans clear blocks around local and connected calendars regardless of filters', () async {
      final localOnly = await _loaded(_emptyStorage());
      final localPlan = localOnly.planFocusTime();
      expect(localPlan.existingBlocks, 0);
      expect(localPlan.targetBlocks, 4);
      expect(localPlan.remaining, 4);
      expect(localPlan.suggestions, hasLength(4));
      expect(
        localPlan.suggestions.any(
          (item) => isSameDay(item.slot.start, DateTime(2026, 12, 30)),
        ),
        isTrue,
      );

      final controller = await _loaded(_emptyStorage());
      final google = controller.connectCalendar(
        provider: CalendarProvider.google,
        name: 'Google Calendar',
        account: 'casey@gmail.com',
        colorValue: CalendarProvider.google.defaultColorValue,
      )!;
      final outlook = controller.connectCalendar(
        provider: CalendarProvider.outlook,
        name: 'Outlook',
        account: 'casey@outlook.com',
        colorValue: CalendarProvider.outlook.defaultColorValue,
      )!;
      // Hiding categories and muting calendars must not hide busy time from
      // automatic focus scheduling.
      controller.toggleCategory('work');
      controller.toggleConnection(google.id);

      final plan = controller.planFocusTime();
      expect(plan.existingBlocks, 0);
      expect(plan.targetBlocks, 4);
      expect(plan.suggestions, hasLength(4));
      // Wednesday morning is blocked by Google's 1:1 and Outlook's pipeline
      // review, so the default morning blocks skip that day.
      expect(
        plan.suggestions.any(
          (item) => isSameDay(item.slot.start, DateTime(2026, 12, 30)),
        ),
        isFalse,
      );
      for (var i = 0; i < plan.suggestions.length; i++) {
        final slot = plan.suggestions[i].slot;
        expect(slot.duration, const Duration(minutes: 90));
        expect(slot.start.isBefore(_now), isFalse);
        expect(slot.start.hour, greaterThanOrEqualTo(9));
        expect(slot.start.weekday, lessThanOrEqualTo(DateTime.friday));
        final candidate = _event(
          id: 'candidate_$i',
          start: slot.start,
          end: slot.end,
          categoryId: focusCategoryId,
        );
        expect(controller.conflictsForEvent(candidate), isEmpty);
      }
      expect(
        controller.events.any((event) => event.connectionId == outlook.id),
        isTrue,
      );

      // A one-off preview preference overrides the saved rules without
      // changing them.
      final afternoon = controller.planFocusTime(
        const FocusPreferences(
          blockMinutes: 60,
          blocksPerWeek: 2,
          bufferMinutes: 0,
          timeOfDay: MeetingTimeOfDay.afternoon,
        ),
      );
      expect(afternoon.suggestions, hasLength(2));
      expect(
        afternoon.suggestions.every((item) => item.slot.start.hour >= 13),
        isTrue,
      );
      expect(controller.focusPreferences, FocusPreferences.defaults);
    });

    test('seeded demo focus events count toward the weekly goal', () async {
      final controller = await _loaded(InMemoryCalendarStorage());
      final plan = controller.planFocusTime();
      expect(plan.existingBlocks, 2);
      expect(plan.targetBlocks, 4);
      expect(plan.remaining, 2);
      expect(plan.isComplete, isFalse);
      expect(plan.suggestions, hasLength(2));
      for (var i = 0; i < plan.suggestions.length; i++) {
        final slot = plan.suggestions[i].slot;
        final candidate = _event(
          id: 'candidate_$i',
          start: slot.start,
          end: slot.end,
          categoryId: focusCategoryId,
        );
        expect(controller.conflictsForEvent(candidate), isEmpty);
      }
    });

    test(
      'applies focus blocks idempotently, meets the goal and undoes cleanly',
      () async {
        final controller = await _loaded(_emptyStorage());
        final plan = controller.planFocusTime();
        final suggestions = plan.suggestions;
        expect(suggestions, hasLength(4));

        final added = controller.applyFocusBlocks(suggestions);
        expect(added, hasLength(4));
        expect(controller.events, hasLength(4));
        for (var i = 0; i < added.length; i++) {
          final event = added[i];
          final slot = suggestions[i].slot;
          expect(event.id, focusBlockId(slot.start));
          expect(event.title, focusBlockTitle);
          expect(event.description, focusBlockDescription);
          expect(event.categoryId, focusCategoryId);
          expect(event.start, slot.start);
          expect(event.end, slot.end);
          expect(event.allDay, isFalse);
          expect(event.recurrence, Recurrence.none);
          expect(event.connectionId, isNull);
        }

        // Re-applying the same suggestions is a no-op.
        expect(controller.applyFocusBlocks(suggestions), isEmpty);
        expect(controller.events, hasLength(4));

        final completed = controller.planFocusTime();
        expect(completed.isComplete, isTrue);
        expect(completed.existingBlocks, 4);
        expect(completed.targetBlocks, 4);
        expect(completed.remaining, 0);
        expect(completed.suggestions, isEmpty);

        // Undo removes exactly the added blocks and reopens the goal.
        for (final event in added) {
          controller.deleteEvent(event.id);
        }
        expect(controller.events, isEmpty);
        final reopened = controller.planFocusTime();
        expect(reopened.existingBlocks, 0);
        expect(reopened.suggestions, hasLength(4));
      },
    );

    test(
      'skips past, invalid, overlapping and batch-colliding suggestions',
      () async {
        final controller = await _loaded(
          _emptyStorage(
            events: [
              _event(
                id: 'blocker',
                title: 'Blocker',
                start: DateTime(2026, 12, 30, 10),
                end: DateTime(2026, 12, 30, 11),
                categoryId: 'work',
              ),
            ],
          ),
        );
        FocusBlockSuggestion suggestion(DateTime start, DateTime end) =>
            FocusBlockSuggestion(
              slot: MeetingSlot(start: start, end: end),
              score: 100,
              reason: 'Clear',
            );

        final blocked = suggestion(
          DateTime(2026, 12, 30, 10, 30),
          DateTime(2026, 12, 30, 11, 30),
        );
        final past = suggestion(
          DateTime(2026, 12, 29, 9),
          DateTime(2026, 12, 29, 10),
        );
        final invalid = suggestion(
          DateTime(2026, 12, 31, 10),
          DateTime(2026, 12, 31, 10),
        );
        final first = suggestion(
          DateTime(2026, 12, 31, 10),
          DateTime(2026, 12, 31, 11),
        );
        final collidesWithFirst = suggestion(
          DateTime(2026, 12, 31, 10, 30),
          DateTime(2026, 12, 31, 11, 30),
        );
        final clear = suggestion(
          DateTime(2027, 1, 1, 10),
          DateTime(2027, 1, 1, 11),
        );

        final added = controller.applyFocusBlocks([
          blocked,
          past,
          invalid,
          first,
          collidesWithFirst,
          clear,
        ]);
        expect(added.map((event) => event.id), [
          focusBlockId(first.slot.start),
          focusBlockId(clear.slot.start),
        ]);
        expect(controller.events, hasLength(3));
        expect(controller.eventById('blocker'), isNotNull);
        final focus = controller.events
            .where((event) => event.categoryId == focusCategoryId)
            .toList();
        expect(focus, hasLength(2));
        expect(focus.every((event) => event.title == focusBlockTitle), isTrue);
        expect(
          focus.every((event) => event.description == focusBlockDescription),
          isTrue,
        );
      },
    );
  });

  group('event conflicts', () {
    test(
      'detects timed overlaps, allows back-to-back, and ignores all-day events',
      () async {
        final controller = await _loaded(
          _emptyStorage(
            events: [
              _event(
                id: 'first',
                title: 'Product sync',
                start: DateTime(2026, 12, 29, 10),
                end: DateTime(2026, 12, 29, 11),
              ),
              _event(
                id: 'second',
                title: 'Client call',
                start: DateTime(2026, 12, 29, 12),
                end: DateTime(2026, 12, 29, 13),
              ),
              _event(
                id: 'birthday',
                title: 'Birthday',
                start: DateTime(2026, 12, 29),
                end: DateTime(2026, 12, 30),
                allDay: true,
                categoryId: 'personal',
              ),
            ],
          ),
        );

        CalendarEvent candidate(
          DateTime start,
          DateTime end, {
          String id = 'new_event',
          bool allDay = false,
        }) => _event(
          id: id,
          title: 'New meeting',
          start: start,
          end: end,
          allDay: allDay,
        );

        List<String> conflictingIds(CalendarEvent event) => controller
            .conflictsForEvent(event)
            .map((occurrence) => occurrence.event.id)
            .toList();

        // Ends exactly when the first event ends — only that event clashes.
        expect(
          conflictingIds(
            candidate(
              DateTime(2026, 12, 29, 10, 30),
              DateTime(2026, 12, 29, 11),
            ),
          ),
          ['first'],
        );

        // Straddles the first meeting and the noon call.
        expect(
          conflictingIds(
            candidate(
              DateTime(2026, 12, 29, 10, 45),
              DateTime(2026, 12, 29, 12, 15),
            ),
          ),
          ['first', 'second'],
        );

        // Back-to-back and the gap between meetings stay bookable.
        for (final range in [
          (DateTime(2026, 12, 29, 9), DateTime(2026, 12, 29, 10)),
          (DateTime(2026, 12, 29, 11), DateTime(2026, 12, 29, 12)),
          (DateTime(2026, 12, 29, 13), DateTime(2026, 12, 29, 14)),
        ]) {
          expect(conflictingIds(candidate(range.$1, range.$2)), isEmpty);
        }

        // An all-day event doesn't block a timed meeting on its day, and an
        // all-day candidate is never treated as a conflict itself.
        expect(
          conflictingIds(
            candidate(DateTime(2026, 12, 30, 9), DateTime(2026, 12, 30, 17)),
          ),
          isEmpty,
        );
        expect(
          conflictingIds(
            candidate(
              DateTime(2026, 12, 29, 10),
              DateTime(2026, 12, 29, 15),
              allDay: true,
            ),
          ),
          isEmpty,
        );
        // Invalid zero-length candidates are ignored rather than throwing.
        expect(
          conflictingIds(
            candidate(
              DateTime(2026, 12, 29, 10, 30),
              DateTime(2026, 12, 29, 10, 30),
            ),
          ),
          isEmpty,
        );
      },
    );

    test(
      'hidden categories and muted connected calendars still block time',
      () async {
        final controller = await _loaded(_emptyStorage());
        final google = controller.connectCalendar(
          provider: CalendarProvider.google,
          name: 'Work Google',
          account: 'casey@gmail.com',
          colorValue: CalendarProvider.google.defaultColorValue,
        )!;
        controller.toggleConnection(google.id);
        controller.toggleCategory('work');
        expect(controller.connectionById(google.id)!.enabled, isFalse);
        expect(controller.isCategoryVisible('work'), isFalse);

        // Google's Roadmap review is 13:00–13:45 today.
        final conflicts = controller.conflictsForEvent(
          _event(
            id: 'new_meeting',
            start: DateTime(2026, 12, 29, 13, 15),
            end: DateTime(2026, 12, 29, 13, 45),
          ),
        );
        expect(conflicts.map((item) => item.event.title), ['Roadmap review']);
      },
    );

    test('editing only reports conflicts that did not already exist', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(
              id: 'first',
              title: 'Product sync',
              start: DateTime(2026, 12, 29, 10),
              end: DateTime(2026, 12, 29, 11),
            ),
            _event(
              id: 'double',
              title: 'Synced overlap',
              start: DateTime(2026, 12, 29, 10, 30),
              end: DateTime(2026, 12, 29, 11, 30),
            ),
            _event(
              id: 'later',
              title: 'Later meeting',
              start: DateTime(2026, 12, 29, 12),
              end: DateTime(2026, 12, 29, 13),
            ),
          ],
        ),
      );
      final original = controller.eventById('double')!;

      // Renaming or shrinking an already-overlapping event is allowed.
      expect(
        controller.conflictsForEvent(original.copyWith(title: 'Renamed')),
        isEmpty,
      );
      expect(
        controller.conflictsForEvent(
          original.copyWith(
            start: DateTime(2026, 12, 29, 10, 45),
            end: DateTime(2026, 12, 29, 11, 15),
          ),
        ),
        isEmpty,
      );

      // Moving onto a new event is blocked and names only the new clash.
      final moved = original.copyWith(
        start: DateTime(2026, 12, 29, 10, 45),
        end: DateTime(2026, 12, 29, 12, 15),
      );
      final fresh = controller.conflictsForEvent(moved);
      expect(fresh.map((item) => item.event.id), ['later']);
      expect(fresh.single.event.title, 'Later meeting');

      // The same range as a brand-new event conflicts with every meeting,
      // including the original synced one.
      expect(
        controller
            .conflictsForEvent(moved.copyWith(id: 'brand_new'))
            .map((item) => item.event.id),
        ['first', 'double', 'later'],
      );

      // Toggling an all-day event to a timed one is checked like a new event.
      final allDay = controller
          .eventById('first')!
          .copyWith(
            allDay: true,
            start: DateTime(2026, 12, 29),
            end: DateTime(2026, 12, 30),
          );
      controller.addEvent(allDay);
      final wasAllDay = controller.conflictsForEvent(
        allDay.copyWith(
          allDay: false,
          start: DateTime(2026, 12, 29, 10, 15),
          end: DateTime(2026, 12, 29, 10, 45),
        ),
      );
      expect(wasAllDay.map((item) => item.event.id), ['double']);
    });

    test('recurring candidates are checked across the coming year', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(
              id: 'daily',
              title: 'Daily standup',
              start: DateTime(2026, 12, 1, 9),
              end: DateTime(2026, 12, 1, 9, 30),
              recurrence: Recurrence.daily,
            ),
            _event(
              id: 'monday',
              title: 'Monday sync',
              start: DateTime(2026, 12, 28, 10),
              end: DateTime(2026, 12, 28, 10, 30),
              recurrence: Recurrence.weekly,
            ),
            _event(
              id: 'budget',
              title: 'Monthly budget review',
              start: DateTime(2027, 1, 1, 18),
              end: DateTime(2027, 1, 1, 19),
              recurrence: Recurrence.monthly,
            ),
          ],
        ),
      );

      // A daily series that started in the past is checked from today onward.
      final dailyClash = controller.conflictsForEvent(
        _event(
          id: 'new_daily',
          title: 'Daily overlap',
          start: DateTime(2026, 12, 1, 9, 15),
          end: DateTime(2026, 12, 1, 9, 45),
          recurrence: Recurrence.daily,
        ),
      );
      expect(dailyClash, isNotEmpty);
      expect(dailyClash.first.event.id, 'daily');
      expect(dailyClash.first.start, DateTime(2026, 12, 29, 9));

      // A new weekly series clashes with the Monday sync on its first Monday.
      final mondayClash = controller.conflictsForEvent(
        _event(
          id: 'new_weekly',
          title: 'New weekly',
          start: DateTime(2027, 1, 4, 10, 15),
          end: DateTime(2027, 1, 4, 10, 45),
          recurrence: Recurrence.weekly,
        ),
      );
      expect(mondayClash, isNotEmpty);
      expect(mondayClash.first.event.id, 'monday');
      expect(mondayClash.first.start, DateTime(2027, 1, 4, 10));

      // Starting at 10:30 is back-to-back with the Monday sync and stays free.
      expect(
        controller.conflictsForEvent(
          _event(
            id: 'new_weekly_ok',
            title: 'New weekly',
            start: DateTime(2027, 1, 4, 10, 30),
            end: DateTime(2027, 1, 4, 11),
            recurrence: Recurrence.weekly,
          ),
        ),
        isEmpty,
      );

      // A Monday-evening weekly series only meets the monthly budget review
      // when the 1st falls on a Monday, but that still counts as a clash.
      final monthlyClash = controller.conflictsForEvent(
        _event(
          id: 'new_weekly_evening',
          title: 'Evening meetup',
          start: DateTime(2026, 12, 28, 18, 30),
          end: DateTime(2026, 12, 28, 19, 30),
          recurrence: Recurrence.weekly,
        ),
      );
      expect(monthlyClash, isNotEmpty);
      expect(monthlyClash.first.event.id, 'budget');
      expect(monthlyClash.first.start, DateTime(2027, 2, 1, 18));
    });
  });

  group('calendars', () {
    test('adds, renames and validates calendar names', () async {
      final controller = await _loaded(_emptyStorage());
      expect(
        controller.addCategory(
          name: 'Side project',
          colorValue: CalendarCategory.presetColors.last,
        ),
        isTrue,
      );
      expect(controller.categories.last.name, 'Side project');
      expect(
        controller.categories.last.colorValue,
        CalendarCategory.presetColors.last,
      );

      expect(
        controller.addCategory(name: '  side PROJECT ', colorValue: 0xFF000000),
        isFalse,
      );
      expect(
        controller.addCategory(name: '   ', colorValue: 0xFF000000),
        isFalse,
      );
      expect(controller.isCategoryNameTaken('side project'), isTrue);

      final id = controller.categories.last.id;
      expect(
        controller.updateCategory(id, name: 'Studio', colorValue: 0xFF14A38B),
        isTrue,
      );
      expect(controller.categoryById(id).name, 'Studio');
      expect(controller.categoryById(id).colorValue, 0xFF14A38B);

      // Renaming a calendar to its own name is fine; reusing another is not.
      expect(
        controller.updateCategory(id, name: 'studio', colorValue: 0xFF14A38B),
        isTrue,
      );
      expect(
        controller.updateCategory(id, name: 'Work', colorValue: 0xFF14A38B),
        isFalse,
      );
      expect(
        controller.updateCategory(
          'missing',
          name: 'Nope',
          colorValue: 0xFF14A38B,
        ),
        isFalse,
      );
    });

    test(
      'deleting a calendar reassigns its events and clears its filter',
      () async {
        final controller = await _loaded(
          _emptyStorage(
            events: [_event(id: 'custom_event', categoryId: 'custom')],
          ),
        );
        // The unknown category on load was normalized to "work"; create a real
        // custom calendar containing an event, then delete it.
        controller.addCategory(name: 'Custom', colorValue: 0xFF3B82F6);
        final customId = controller.categories.last.id;
        controller.updateEvent(
          _event(id: 'custom_event', categoryId: customId),
        );
        controller.toggleCategory(customId);

        expect(controller.deleteCategory(customId), isTrue);
        expect(
          controller.categories.any((category) => category.id == customId),
          isFalse,
        );
        expect(controller.eventById('custom_event')!.categoryId, 'work');
        expect(controller.hiddenCategoryIds.contains(customId), isFalse);
        expect(controller.deleteCategory('missing'), isFalse);
      },
    );

    test('the last remaining calendar cannot be deleted', () async {
      final controller = await _loaded(_emptyStorage());
      while (controller.categories.length > 1) {
        expect(
          controller.deleteCategory(controller.categories.last.id),
          isTrue,
        );
      }
      expect(
        controller.deleteCategory(controller.categories.first.id),
        isFalse,
      );
      expect(controller.categories, hasLength(1));
    });

    test('event counts include every event in a calendar', () async {
      final controller = await _loaded(
        _emptyStorage(
          events: [
            _event(id: 'a', categoryId: 'work'),
            _event(id: 'b', categoryId: 'work'),
            _event(id: 'c', categoryId: 'focus'),
          ],
        ),
      );
      expect(controller.eventCountForCategory('work'), 2);
      expect(controller.eventCountForCategory('focus'), 1);
      expect(controller.eventCountForCategory('health'), 0);
    });
  });
}
