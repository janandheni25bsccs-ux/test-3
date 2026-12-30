import 'package:calendar_craft/app.dart';
import 'package:calendar_craft/data/auth_storage.dart';
import 'package:calendar_craft/data/calendar_storage.dart';
import 'package:calendar_craft/models/calendar_connection.dart';
import 'package:calendar_craft/models/calendar_event.dart';
import 'package:calendar_craft/models/calendar_view_mode.dart';
import 'package:calendar_craft/models/focus_time.dart';
import 'package:calendar_craft/models/meeting_slot.dart';
import 'package:calendar_craft/screens/auth_screen.dart';
import 'package:calendar_craft/screens/calendar_shell.dart';
import 'package:calendar_craft/state/auth_controller.dart';
import 'package:calendar_craft/state/calendar_controller.dart';
import 'package:calendar_craft/widgets/agenda_view.dart';
import 'package:calendar_craft/widgets/calendar_connections.dart';
import 'package:calendar_craft/widgets/event_actions.dart';
import 'package:calendar_craft/widgets/focus_schedule_dialog.dart';
import 'package:calendar_craft/widgets/meeting_slot_dialog.dart';
import 'package:calendar_craft/widgets/mobile_month.dart';
import 'package:calendar_craft/widgets/mobile_schedule.dart';
import 'package:calendar_craft/widgets/month_view.dart';
import 'package:calendar_craft/widgets/schedule_rail.dart';
import 'package:calendar_craft/widgets/sidebar.dart';
import 'package:calendar_craft/widgets/timeline_view.dart';
import 'package:calendar_craft/widgets/top_navigation.dart';
import 'package:calendar_craft/widgets/unified_calendar_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final DateTime _fixedNow = DateTime(2026, 12, 29, 10, 15);

Future<void> _loadFonts() async {
  final jakarta = FontLoader('PlusJakartaSans')
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Variable.ttf'));
  await jakarta.load();

  final serif = FontLoader('InstrumentSerif')
    ..addFont(rootBundle.load('assets/fonts/InstrumentSerif-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/InstrumentSerif-Italic.ttf'));
  await serif.load();
}

Future<AuthController> _signedInAuth({InMemoryAuthStorage? storage}) async {
  final auth = AuthController(
    storage: storage ?? InMemoryAuthStorage(),
    clock: () => _fixedNow,
  );
  await auth.load();
  final result = await auth.signUp(
    name: 'Casey Carter',
    email: 'casey@example.com',
    password: 'craft1234',
  );
  expect(result.success, isTrue, reason: result.message);
  return auth;
}

Future<AuthController> _pumpAuthApp(
  WidgetTester tester, {
  required Size size,
  InMemoryCalendarStorage? storage,
  InMemoryAuthStorage? authStorage,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final controller = CalendarController(
    storage: storage ?? InMemoryCalendarStorage(),
    clock: () => _fixedNow,
  );
  await controller.load();
  final auth = AuthController(
    storage: authStorage ?? InMemoryAuthStorage(),
    clock: () => _fixedNow,
  );
  await auth.load();
  await tester.pumpWidget(
    CalendarCraftApp(controller: controller, authController: auth),
  );
  await tester.pumpAndSettle();
  return auth;
}

Future<CalendarController> _pumpApp(
  WidgetTester tester, {
  required Size size,
  InMemoryCalendarStorage? storage,
  AuthController? authController,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final controller = CalendarController(
    storage: storage ?? InMemoryCalendarStorage(),
    clock: () => _fixedNow,
  );
  await controller.load();
  final auth = authController ?? await _signedInAuth();
  await tester.pumpWidget(
    CalendarCraftApp(controller: controller, authController: auth),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_loadFonts);

  group('responsive shell', () {
    testWidgets(
      'desktop shows persistent sidebar, top navigation, month grid and day rail',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        expect(controller.viewMode, CalendarViewMode.month);
        expect(find.byType(Sidebar), findsOneWidget);
        expect(find.byType(TopNavigation), findsOneWidget);
        expect(find.byType(CalendarToolbar), findsOneWidget);
        expect(find.byType(MonthView), findsOneWidget);
        expect(find.byType(ScheduleRail), findsOneWidget);
        expect(find.byTooltip('Open sidebar'), findsNothing);
        expect(find.text('DAY DETAILS'), findsOneWidget);
        expect(find.text('Team standup'), findsWidgets);

        // Category filters live in the sidebar and update every view.
        final workFilter = find.descendant(
          of: find.byType(Sidebar),
          matching: find.text('Work'),
        );
        await tester.ensureVisible(workFilter);
        await tester.pumpAndSettle();
        await tester.tap(workFilter);
        await tester.pumpAndSettle();
        expect(controller.hiddenCategoryIds, contains('work'));
        expect(find.text('Show all (1 hidden)'), findsOneWidget);
        expect(find.text('Product sync'), findsNothing);

        // The calendars list scrolls inside the sidebar; reveal the reset action.
        await tester.ensureVisible(find.text('Show all (1 hidden)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show all (1 hidden)'));
        await tester.pumpAndSettle();
        expect(controller.hiddenCategoryIds, isEmpty);
        expect(find.text('Product sync'), findsWidgets);

        // Theme control flips the MaterialApp and is reflected in the controller.
        await tester.tap(find.byTooltip('Switch to dark mode'));
        await tester.pumpAndSettle();
        expect(controller.themeMode, ThemeMode.dark);
        expect(
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
          ThemeMode.dark,
        );
        expect(find.byTooltip('Switch to light mode'), findsOneWidget);
      },
    );

    testWidgets(
      'tablet uses a drawer, hide the rail and show the toolbar view switcher',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1024, 768));

        expect(find.byTooltip('Open sidebar'), findsOneWidget);
        expect(find.byType(MonthView), findsOneWidget);
        expect(find.byType(ScheduleRail), findsNothing);
        expect(find.byType(TopNavigation), findsOneWidget);

        // The toolbar carries the view switcher on tablet.
        expect(find.text('Month'), findsOneWidget);
        expect(find.text('Week'), findsOneWidget);
        expect(find.text('Day'), findsOneWidget);
        expect(find.text('Agenda'), findsOneWidget);

        await tester.tap(find.byTooltip('Open sidebar'));
        await tester.pumpAndSettle();
        expect(find.byType(Sidebar), findsOneWidget);
        expect(find.text('Settings & appearance'), findsOneWidget);

        // Picking a view from the drawer closes it and switches the workspace.
        final weekItem = find.descendant(
          of: find.byType(Sidebar),
          matching: find.text('Week'),
        );
        await tester.tap(weekItem);
        await tester.pumpAndSettle(const Duration(milliseconds: 300));
        expect(controller.viewMode, CalendarViewMode.week);
        expect(find.byType(WeekTimelineView), findsOneWidget);

        // Dispose the timeline's periodic clock timer before the test ends.
        await _unmount(tester);
      },
    );

    testWidgets(
      'phone shows compact month, bottom navigation, FAB and responsive view modes',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(390, 844));

        expect(find.byType(MobileMonthView), findsOneWidget);
        expect(find.byType(ScheduleRail), findsNothing);
        expect(find.text('New event'), findsOneWidget);
        expect(find.byType(Sidebar), findsNothing);
        for (final label in ['Month', 'Week', 'Day', 'Agenda', 'Settings']) {
          expect(
            find.text(label),
            findsOneWidget,
            reason: '$label should appear in the bottom navigation',
          );
        }

        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();
        expect(controller.viewMode, CalendarViewMode.week);
        expect(find.byType(MobileWeekView), findsOneWidget);

        await tester.tap(find.text('Day'));
        await tester.pumpAndSettle();
        expect(controller.viewMode, CalendarViewMode.day);
        expect(find.byType(DayAgendaList), findsOneWidget);
        expect(find.byType(MobileWeekView), findsNothing);

        await tester.tap(find.text('Agenda'));
        await tester.pumpAndSettle();
        expect(controller.viewMode, CalendarViewMode.agenda);
        expect(find.byType(AgendaView), findsOneWidget);
        expect(find.text('Next 120 days'), findsOneWidget);

        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('Calendars'), findsOneWidget);
        expect(find.text('Data & storage'), findsOneWidget);
        expect(find.text('Theme'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Appearance'), findsNothing);

        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileMonthView), findsOneWidget);
      },
    );
  });

  group('creating events', () {
    testWidgets('new event shortcut opens the dialog and saves an event', (
      tester,
    ) async {
      final controller = await _pumpApp(tester, size: const Size(1440, 900));

      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pumpAndSettle();
      expect(find.text('Create event'), findsOneWidget);
      expect(find.text('TITLE'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Astronomy night',
      );
      await tester.tap(find.text('Create event'));
      await tester.pumpAndSettle();

      expect(find.text('Create event'), findsNothing);
      expect(find.text('Event created'), findsOneWidget);
      final created = controller.events
          .where((event) => event.title == 'Astronomy night')
          .toList();
      expect(created, hasLength(1));
      expect(created.single.start, DateTime(2026, 12, 29, 11));
      expect(created.single.end, DateTime(2026, 12, 29, 12));
      expect(created.single.categoryId, 'work');
      expect(created.single.reminderMinutes, isNull);
      expect(find.text('Astronomy night'), findsWidgets);
    });

    testWidgets('validation keeps the dialog open when the title is blank', (
      tester,
    ) async {
      final controller = await _pumpApp(tester, size: const Size(1440, 900));
      final before = controller.events.length;

      await tester.tap(find.byTooltip('New event (N)'));
      await tester.pumpAndSettle();
      expect(find.text('Create event'), findsOneWidget);

      await tester.tap(find.text('Create event'));
      await tester.pumpAndSettle();
      expect(find.text('Give your event a title'), findsOneWidget);
      expect(find.text('Create event'), findsOneWidget);
      expect(controller.events.length, before);
    });

    testWidgets('phone FAB opens a bottom-sheet editor and saves', (
      tester,
    ) async {
      final controller = await _pumpApp(tester, size: const Size(390, 844));
      final before = controller.events.length;

      await tester.tap(find.byTooltip('New event (N)'));
      await tester.pumpAndSettle();
      expect(find.text('Create event'), findsOneWidget);
      expect(find.text('TITLE'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Call mom');
      await tester.tap(find.text('Create event'));
      await tester.pumpAndSettle();

      expect(controller.events.length, before + 1);
      final created = controller.events.singleWhere(
        (event) => event.title == 'Call mom',
      );
      expect(created.start, DateTime(2026, 12, 29, 11));
      expect(find.text('Event created'), findsOneWidget);
    });
  });

  group('overlap prevention', () {
    testWidgets(
      'creating an overlapping event shows an inline error and saves nothing',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));
        controller.addEvent(
          CalendarEvent(
            id: 'design_sync',
            title: 'Design sync',
            start: DateTime(2026, 12, 29, 11, 15),
            end: DateTime(2026, 12, 29, 11, 45),
            categoryId: 'work',
            createdAt: _fixedNow,
            updatedAt: _fixedNow,
          ),
        );
        await tester.pumpAndSettle();
        final before = controller.events.length;

        // A new event defaults to today at 11:00–12:00, which collides here.
        await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField).first,
          'Overlapping meeting',
        );
        await tester.tap(find.text('Create event'));
        await tester.pumpAndSettle();

        // The dialog stays open with a clear inline reason and nothing saves.
        expect(find.text('Create event'), findsOneWidget);
        expect(
          find.text('Overlaps “Design sync” (11:15 AM – 11:45 AM).'),
          findsOneWidget,
        );
        expect(controller.events.length, before);
        expect(
          controller.events.any(
            (event) => event.title == 'Overlapping meeting',
          ),
          isFalse,
        );
      },
    );

    testWidgets(
      'editing an event into a conflict is blocked until the clash is removed',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        // Yoga flow meets on Mondays without clashes. Repeating it every day
        // would collide with Pottery class (Thu 5:30–7:00 PM) and more.
        await tester.tap(find.text('Search events, places…'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'yoga');
        await tester.pump();
        await tester.tap(find.text('Yoga flow'));
        await tester.pumpAndSettle();
        expect(find.text('Edit event'), findsOneWidget);

        await tester.tap(find.text('Does not repeat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Every day').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();

        expect(find.text('Save changes'), findsOneWidget);
        expect(
          find.textContaining('Overlaps “Pottery class” on Thu, 31 Dec'),
          findsOneWidget,
        );
        expect(controller.eventById('seed_yoga')!.recurrence, Recurrence.none);
        expect(find.text('Yoga flow'), findsWidgets);

        // Switching to monthly (the 28th) has no conflicts, so saving succeeds.
        await tester.tap(find.text('Every day'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Every month').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();

        expect(find.text('Save changes'), findsNothing);
        expect(
          controller.eventById('seed_yoga')!.recurrence,
          Recurrence.monthly,
        );
        expect(find.text('Event updated'), findsOneWidget);
      },
    );
  });

  group('search, editing and shortcuts', () {
    testWidgets(
      'search finds seeded events and can turn a miss into a new event',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        await tester.tap(find.text('Search events, places…'));
        await tester.pumpAndSettle();
        expect(find.text('UP NEXT'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'yoga');
        await tester.pump();
        expect(find.text('Yoga flow'), findsOneWidget);
        expect(find.textContaining('· Health'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Astronomy night');
        await tester.pump();
        expect(find.text('No events found'), findsOneWidget);
        expect(find.text('Create “Astronomy night”'), findsOneWidget);

        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.text('Create event'), findsOneWidget);
        expect(find.text('Astronomy night'), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(3));

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Create event'), findsNothing);
        expect(
          controller.events.any((event) => event.title == 'Astronomy night'),
          isFalse,
        );
      },
    );

    testWidgets(
      'tapping a search hit opens that event for editing and saves changes',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        await tester.tap(find.text('Search events, places…'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'yoga');
        await tester.pump();
        expect(find.text('1 MATCH'), findsOneWidget);

        await tester.tap(find.text('Yoga flow'));
        await tester.pumpAndSettle();
        expect(find.text('Edit event'), findsOneWidget);
        expect(find.text('Save changes'), findsOneWidget);

        await tester.enterText(
          find.byType(TextFormField).first,
          'Yoga flow — evening',
        );
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();

        expect(find.text('Event updated'), findsOneWidget);
        expect(controller.eventById('seed_yoga')!.title, 'Yoga flow — evening');
      },
    );

    testWidgets(
      'desktop keyboard shortcuts navigate periods and switch views',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(controller.anchorDate, DateTime(2027, 1, 29));
        expect(controller.selectedDate, DateTime(2027, 1, 29));

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(controller.anchorDate, DateTime(2026, 12, 29));

        await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
        await tester.pumpAndSettle();
        expect(controller.viewMode, CalendarViewMode.week);
        expect(find.byType(WeekTimelineView), findsOneWidget);

        // Close the week timeline so its 30-second clock timer is disposed.
        controller.setViewMode(CalendarViewMode.month);
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
        await tester.pumpAndSettle();
        expect(controller.viewMode, CalendarViewMode.day);
        expect(find.byType(DayTimelineView), findsOneWidget);

        controller.setViewMode(CalendarViewMode.month);
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.pumpAndSettle();
        expect(controller.viewMode, CalendarViewMode.agenda);
        expect(find.byType(AgendaView), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
        await tester.pumpAndSettle();
        expect(controller.viewMode, CalendarViewMode.month);
        expect(find.byType(MonthView), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
        await tester.pumpAndSettle();
        expect(controller.anchorDate, DateTime(2026, 12, 29));
      },
    );

    testWidgets('delete from the editor can be undone', (tester) async {
      final controller = await _pumpApp(tester, size: const Size(1440, 900));

      await tester.tap(find.text('Search events, places…'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'farmers');
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Farmers market'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit event'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this event?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(controller.eventById('seed_market'), isNull);
      expect(find.text('Event deleted'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(controller.eventById('seed_market'), isNotNull);
      expect(controller.eventById('seed_market')!.title, 'Farmers market');
    });

    testWidgets(
      'event card menu can delete with confirmation and undo, then edit',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));
        expect(controller.eventById('seed_product_sync'), isNotNull);

        await tester.tap(
          find.byKey(const Key('event-actions-seed_product_sync')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Edit event'), findsOneWidget);
        expect(find.text('Delete event'), findsOneWidget);

        await tester.tap(find.text('Delete event'));
        await tester.pumpAndSettle();
        expect(find.text('Delete this event?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(controller.eventById('seed_product_sync'), isNull);
        expect(find.text('Event deleted'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(controller.eventById('seed_product_sync'), isNotNull);

        await tester.tap(
          find.byKey(const Key('event-actions-seed_product_sync')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit event'));
        await tester.pumpAndSettle();
        expect(find.text('Save changes'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Save changes'), findsNothing);
      },
    );

    testWidgets('right-clicking an event pill opens the edit and delete menu', (
      tester,
    ) async {
      await _pumpApp(tester, size: const Size(1440, 900));
      final pill = find
          .descendant(
            of: find.byType(MonthView),
            matching: find.byType(EventContextMenuRegion),
          )
          .first;

      await tester.tap(pill, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('Delete event'), findsOneWidget);

      await tester.tap(find.text('Delete event'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Delete this'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('long-pressing an event card opens the action menu', (
      tester,
    ) async {
      await _pumpApp(tester, size: const Size(1440, 900));
      await tester.longPress(
        find.descendant(
          of: find.byType(ScheduleRail),
          matching: find.text('Product sync'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('Delete event'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    });
  });

  group('connected calendars', () {
    testWidgets(
      'settings connects multiple calendars, toggles one off and disconnects another',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        await tester.tap(find.text('Settings & appearance'));
        await tester.pumpAndSettle();
        expect(find.text('Connected calendars'), findsOneWidget);
        expect(find.text('Every schedule, one calm view'), findsOneWidget);

        // Connect a Google account.
        await tester.tap(find.byKey(const Key('connect-calendar-button')));
        await tester.pumpAndSettle();
        expect(find.byType(ConnectCalendarDialog), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('connect-calendar-account')),
          'casey@gmail.com',
        );
        await tester.ensureVisible(
          find.byKey(const Key('connect-calendar-submit')),
        );
        await tester.tap(find.byKey(const Key('connect-calendar-submit')));
        await tester.pumpAndSettle();

        expect(find.byType(ConnectCalendarDialog), findsNothing);
        expect(controller.connections, hasLength(1));
        final google = controller.connections.first;
        expect(google.provider, CalendarProvider.google);
        expect(google.name, 'Google Calendar');
        expect(google.account, 'casey@gmail.com');
        expect(controller.eventCountForConnection(google.id), 3);
        expect(find.text('3 events · Synced just now'), findsOneWidget);

        // Connect a second account with a custom label and a different provider.
        await tester.tap(find.byKey(const Key('connect-calendar-button')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('connect-provider-outlook')),
        );
        await tester.tap(find.byKey(const Key('connect-provider-outlook')));
        await tester.pumpAndSettle();
        final nameField = tester.widget<TextField>(
          find.byKey(const Key('connect-calendar-name')),
        );
        expect(nameField.controller!.text, 'Microsoft Outlook');
        await tester.enterText(
          find.byKey(const Key('connect-calendar-name')),
          'Client Outlook',
        );
        await tester.enterText(
          find.byKey(const Key('connect-calendar-account')),
          'casey@outlook.com',
        );
        await tester.ensureVisible(
          find.byKey(const Key('connect-calendar-submit')),
        );
        await tester.tap(find.byKey(const Key('connect-calendar-submit')));
        await tester.pumpAndSettle();

        expect(controller.connections, hasLength(2));
        final outlook = controller.connections.last;
        expect(outlook.provider, CalendarProvider.outlook);
        expect(outlook.name, 'Client Outlook');
        expect(controller.connectionById(google.id), isNotNull);
        expect(controller.connectionById(outlook.id), isNotNull);

        // Duplicate accounts are rejected inline without closing the dialog.
        await tester.tap(find.byKey(const Key('connect-calendar-button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('connect-calendar-account')),
          'CASEY@gmail.com',
        );
        await tester.ensureVisible(
          find.byKey(const Key('connect-calendar-submit')),
        );
        await tester.tap(find.byKey(const Key('connect-calendar-submit')));
        await tester.pumpAndSettle();
        expect(find.text('This account is already connected.'), findsOneWidget);
        expect(find.byType(ConnectCalendarDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(controller.connections, hasLength(2));

        // Hide the first calendar's events from every view.
        final googleSwitch = find.byKey(Key('connection-switch-${google.id}'));
        await tester.ensureVisible(googleSwitch);
        await tester.pumpAndSettle();
        await tester.tap(googleSwitch);
        await tester.pumpAndSettle();
        expect(controller.connectionById(google.id)!.enabled, isFalse);
        expect(find.text('Hidden · 3 events'), findsOneWidget);
        expect(controller.search('Roadmap review'), isEmpty);

        // Sync action updates the timestamp without removing events.
        final syncButton = find.byKey(Key('connection-sync-${google.id}'));
        await tester.ensureVisible(syncButton);
        await tester.pumpAndSettle();
        await tester.tap(syncButton);
        await tester.pumpAndSettle();
        expect(controller.connectionById(google.id)!.lastSyncedAt, _fixedNow);

        // Disconnect the second calendar after confirming.
        final disconnect = find.byKey(
          Key('connection-disconnect-${outlook.id}'),
        );
        await tester.ensureVisible(disconnect);
        await tester.pumpAndSettle();
        await tester.tap(disconnect);
        await tester.pumpAndSettle();
        expect(find.text('Disconnect “Client Outlook”?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('disconnect-calendar-confirm')));
        await tester.pumpAndSettle();
        expect(controller.connections, hasLength(1));
        expect(controller.connectionById(outlook.id), isNull);
        expect(
          controller.events.any((event) => event.connectionId == outlook.id),
          isFalse,
        );
        expect(controller.eventCountForConnection(google.id), 3);
      },
    );

    testWidgets(
      'sidebar connects an ICS feed, validates the URL, filters events and keeps the source when editing',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        final sidebarConnect = find.byKey(
          const Key('sidebar-connect-calendar'),
        );
        await tester.ensureVisible(sidebarConnect);
        await tester.pumpAndSettle();
        await tester.tap(sidebarConnect);
        await tester.pumpAndSettle();
        expect(find.byType(ConnectCalendarDialog), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('connect-provider-ics')),
        );
        await tester.tap(find.byKey(const Key('connect-provider-ics')));
        await tester.pumpAndSettle();
        expect(find.text('ICS / Webcal feed'), findsWidgets);

        await tester.enterText(
          find.byKey(const Key('connect-calendar-name')),
          'Design community',
        );
        await tester.enterText(
          find.byKey(const Key('connect-calendar-account')),
          'not-a-feed',
        );
        await tester.ensureVisible(
          find.byKey(const Key('connect-calendar-submit')),
        );
        await tester.tap(find.byKey(const Key('connect-calendar-submit')));
        await tester.pumpAndSettle();
        expect(
          find.text('Use a full http(s) or webcal address.'),
          findsOneWidget,
        );
        expect(controller.connections, isEmpty);

        await tester.enterText(
          find.byKey(const Key('connect-calendar-account')),
          'https://example.com/team.ics',
        );
        await tester.tap(find.byKey(const Key('connect-calendar-submit')));
        await tester.pumpAndSettle();
        expect(controller.connections, hasLength(1));
        final feed = controller.connections.single;
        expect(feed.provider, CalendarProvider.ics);
        expect(feed.name, 'Design community');
        expect(feed.account, 'https://example.com/team.ics');
        expect(find.text('Community meetup'), findsWidgets);

        // The sidebar lists the connection and can toggle its events.
        final sidebarRow = find.byTooltip(
          'ICS / Webcal feed · https://example.com/team.ics',
        );
        expect(sidebarRow, findsOneWidget);
        await tester.ensureVisible(sidebarRow);
        await tester.pumpAndSettle();
        await tester.tap(sidebarRow);
        await tester.pumpAndSettle();
        expect(controller.connectionById(feed.id)!.enabled, isFalse);
        expect(find.text('Community meetup'), findsNothing);
        await tester.tap(sidebarRow);
        await tester.pumpAndSettle();
        expect(controller.connectionById(feed.id)!.enabled, isTrue);
        expect(find.text('Community meetup'), findsWidgets);

        // Editing a synced event keeps it linked to its calendar.
        await tester.tap(
          find.descendant(
            of: find.byType(ScheduleRail),
            matching: find.text('Community meetup'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('From Design community'), findsOneWidget);
        await tester.enterText(
          find.byType(TextFormField).first,
          'Community meetup — updated',
        );
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();
        final updated = controller.events.singleWhere(
          (event) => event.title == 'Community meetup — updated',
        );
        expect(updated.connectionId, feed.id);
        expect(controller.eventCountForConnection(feed.id), 3);
      },
    );

    testWidgets(
      'unified view merges events from multiple calendars and filters them in place',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));
        expect(find.byType(UnifiedCalendarBar), findsNothing);

        final google = controller.connectCalendar(
          provider: CalendarProvider.google,
          name: 'Work Google',
          account: 'casey@gmail.com',
          colorValue: CalendarProvider.google.defaultColorValue,
        )!;
        final outlook = controller.connectCalendar(
          provider: CalendarProvider.outlook,
          name: 'Client Outlook',
          account: 'casey@outlook.com',
          colorValue: CalendarProvider.outlook.defaultColorValue,
        )!;
        await tester.pumpAndSettle();

        // The unified strip presents every connected calendar in one place.
        expect(find.byType(UnifiedCalendarBar), findsOneWidget);
        expect(find.text('Unified view'), findsOneWidget);
        expect(find.text('2 calendars · 6 events together'), findsOneWidget);
        expect(find.byKey(const Key('unified-calendar-all')), findsOneWidget);
        final googleChip = find.byKey(
          Key('unified-calendar-chip-${google.id}'),
        );
        final outlookChip = find.byKey(
          Key('unified-calendar-chip-${outlook.id}'),
        );
        expect(googleChip, findsOneWidget);
        expect(outlookChip, findsOneWidget);
        expect(
          find.descendant(of: googleChip, matching: find.text('Work Google')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: outlookChip,
            matching: find.text('Client Outlook'),
          ),
          findsOneWidget,
        );

        // All three sources sit together in the same day rail.
        final rail = find.byType(ScheduleRail);
        expect(
          find.descendant(of: rail, matching: find.text('Product sync')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: rail, matching: find.text('Roadmap review')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: rail, matching: find.text('Client check-in')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: rail, matching: find.text('Work Google')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: rail, matching: find.text('Client Outlook')),
          findsOneWidget,
        );

        // Each calendar drives its own accent instead of the shared category.
        final googleEvent = controller.events.firstWhere(
          (event) => event.connectionId == google.id,
        );
        final outlookEvent = controller.events.firstWhere(
          (event) => event.connectionId == outlook.id,
        );
        final localEvent = controller.eventById('seed_product_sync')!;
        expect(controller.colorForEvent(googleEvent), const Color(0xFF4285F4));
        expect(controller.colorForEvent(outlookEvent), const Color(0xFF0F6CBD));
        expect(
          controller.colorForEvent(localEvent),
          isNot(controller.colorForEvent(googleEvent)),
        );

        // Hiding Google from the strip removes only its events.
        await tester.tap(googleChip);
        await tester.pumpAndSettle();
        expect(controller.connectionById(google.id)!.enabled, isFalse);
        expect(
          find.descendant(of: rail, matching: find.text('Roadmap review')),
          findsNothing,
        );
        expect(
          find.descendant(of: rail, matching: find.text('Client check-in')),
          findsOneWidget,
        );
        expect(find.text('1 of 2 calendars · 3 events shown'), findsOneWidget);

        // "All" brings every calendar back into the unified view.
        await tester.tap(find.byKey(const Key('unified-calendar-all')));
        await tester.pumpAndSettle();
        expect(controller.connectionById(google.id)!.enabled, isTrue);
        expect(controller.connectionById(outlook.id)!.enabled, isTrue);
        expect(find.text('2 calendars · 6 events together'), findsOneWidget);
        expect(
          find.descendant(of: rail, matching: find.text('Roadmap review')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: rail, matching: find.text('Client check-in')),
          findsOneWidget,
        );

        // The same merged schedule carries into week view.
        controller.setViewMode(CalendarViewMode.week);
        await tester.pumpAndSettle();
        expect(find.byType(WeekTimelineView), findsOneWidget);
        expect(find.text('Roadmap review'), findsWidgets);
        expect(find.text('Client check-in'), findsWidgets);
        expect(find.byType(UnifiedCalendarBar), findsOneWidget);

        // Leave the week timeline so its periodic clock timer is disposed.
        controller.setViewMode(CalendarViewMode.month);
        await tester.pumpAndSettle();
      },
    );
  });

  group('meeting slot finder', () {
    String slotKey(DateTime start, {String prefix = 'meeting-slot'}) {
      String two(int value) => value.toString().padLeft(2, '0');
      return '$prefix-${start.year}${two(start.month)}${two(start.day)}-'
          '${two(start.hour)}${two(start.minute)}';
    }

    String suggestionKey(DateTime start) =>
        slotKey(start, prefix: 'meeting-suggestion');

    String countLabel(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('meeting-slot-count'))).data!;

    testWidgets('desktop finds clear times across sources and books a slot', (
      tester,
    ) async {
      final controller = await _pumpApp(tester, size: const Size(1440, 900));
      final google = controller.connectCalendar(
        provider: CalendarProvider.google,
        name: 'Work Google',
        account: 'casey@gmail.com',
        colorValue: CalendarProvider.google.defaultColorValue,
      )!;
      final outlook = controller.connectCalendar(
        provider: CalendarProvider.outlook,
        name: 'Client Outlook',
        account: 'casey@outlook.com',
        colorValue: CalendarProvider.outlook.defaultColorValue,
      )!;
      await tester.pumpAndSettle();

      expect(find.text('Find a time'), findsOneWidget);
      await tester.tap(find.byKey(const Key('find-time-button')));
      await tester.pumpAndSettle();

      expect(find.byType(FindMeetingTimeDialog), findsOneWidget);
      expect(find.text('Available times'), findsOneWidget);
      expect(find.text('Today · Tue, 29 Dec'), findsOneWidget);

      var expected = controller.findMeetingSlots(
        MeetingSlotQuery(connectionIds: {google.id, outlook.id}),
      );
      expect(expected.length, greaterThan(10));
      expect(countLabel(tester), '${expected.length} slots');

      // Connected calendars are checked by default alongside the local one.
      expect(find.byKey(Key('meeting-source-${google.id}')), findsOneWidget);
      expect(find.byKey(Key('meeting-source-${outlook.id}')), findsOneWidget);

      // Expand today so blocked afternoon times are actually laid out.
      await tester.tap(find.byKey(const Key('meeting-day-more-2026-12-29')));
      await tester.pumpAndSettle();
      // 13:00 is blocked by Google's Roadmap review, 14:30 by Outlook's
      // Client check-in — their edges (13:45 and 15:00) stay bookable.
      expect(
        find.byKey(Key(slotKey(DateTime(2026, 12, 29, 13)))),
        findsNothing,
      );
      expect(
        find.byKey(Key(slotKey(DateTime(2026, 12, 29, 13, 45)))),
        findsOneWidget,
      );
      expect(
        find.byKey(Key(slotKey(DateTime(2026, 12, 29, 14, 30)))),
        findsNothing,
      );
      expect(
        find.byKey(Key(slotKey(DateTime(2026, 12, 29, 15)))),
        findsOneWidget,
      );

      // Stop checking Google: its 13:00 block should release that slot.
      await tester.tap(find.byKey(Key('meeting-source-${google.id}')));
      await tester.pumpAndSettle();
      expected = controller.findMeetingSlots(
        MeetingSlotQuery(connectionIds: {outlook.id}),
      );
      expect(countLabel(tester), '${expected.length} slots');
      await tester.tap(find.byKey(const Key('meeting-day-more-2026-12-29')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key(slotKey(DateTime(2026, 12, 29, 13)))),
        findsOneWidget,
      );
      // Outlook's Client check-in still blocks its 14:30 start.
      expect(
        find.byKey(Key(slotKey(DateTime(2026, 12, 29, 14, 30)))),
        findsNothing,
      );

      // A one-hour meeting yields fewer slots than a 30-minute one.
      await tester.tap(find.byKey(const Key('meeting-duration-60')));
      await tester.pumpAndSettle();
      final hourQuery = MeetingSlotQuery(
        durationMinutes: 60,
        connectionIds: {outlook.id},
      );
      final hourSlots = controller.findMeetingSlots(hourQuery);
      expect(hourSlots.length, lessThan(expected.length));
      expect(countLabel(tester), '${hourSlots.length} slots');

      // Booking the earliest slot pre-fills the editor and creates the event.
      final slot = hourSlots.first;
      expect(slot.start, DateTime(2026, 12, 29, 10, 45));
      final tile = find.byKey(Key(slotKey(slot.start)));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(FindMeetingTimeDialog), findsNothing);
      expect(find.text('Create event'), findsOneWidget);
      final titleField = tester.widget<TextFormField>(
        find.byType(TextFormField).first,
      );
      expect(titleField.controller!.text, 'Meeting');

      await tester.tap(find.text('Create event'));
      await tester.pumpAndSettle();
      final created = controller.events.singleWhere(
        (event) => event.title == 'Meeting',
      );
      expect(created.start, slot.start);
      expect(created.end, slot.end);
      expect(created.allDay, isFalse);
      expect(find.text('Event created'), findsOneWidget);
    });

    testWidgets(
      'automatically suggests ranked times and books the best match',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));
        await tester.tap(find.byKey(const Key('find-time-button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('meeting-suggestions')), findsOneWidget);
        expect(find.text('Suggested for you'), findsOneWidget);
        expect(find.text('Best match'), findsOneWidget);
        expect(find.text('Good option'), findsNWidgets(2));

        final initial = controller.suggestedMeetingSlots(
          const MeetingSlotQuery(),
        );
        expect(initial, hasLength(3));
        for (final suggestion in initial) {
          expect(
            find.byKey(Key(suggestionKey(suggestion.slot.start))),
            findsOneWidget,
          );
        }
        expect(find.text(initial.first.reason), findsWidgets);

        // Changing the meeting length re-ranks suggestions immediately.
        await tester.tap(find.byKey(const Key('meeting-duration-60')));
        await tester.pumpAndSettle();
        final hourly = controller.suggestedMeetingSlots(
          const MeetingSlotQuery(durationMinutes: 60),
        );
        expect(hourly, hasLength(3));
        for (final suggestion in hourly) {
          expect(
            find.byKey(Key(suggestionKey(suggestion.slot.start))),
            findsOneWidget,
          );
        }
        expect(find.text('Best match'), findsOneWidget);

        // The best match is one tap away from a prefilled event.
        await tester.tap(find.byKey(const Key('meeting-duration-30')));
        await tester.pumpAndSettle();
        final best = initial.first;
        final card = find.byKey(Key(suggestionKey(best.slot.start)));
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();

        expect(find.byType(FindMeetingTimeDialog), findsNothing);
        expect(find.text('Create event'), findsOneWidget);
        final titleField = tester.widget<TextFormField>(
          find.byType(TextFormField).first,
        );
        expect(titleField.controller!.text, 'Meeting');

        await tester.tap(find.text('Create event'));
        await tester.pumpAndSettle();
        final created = controller.events.singleWhere(
          (event) => event.title == 'Meeting',
        );
        expect(created.start, best.slot.start);
        expect(created.end, best.slot.end);
        expect(find.text('Event created'), findsOneWidget);
      },
    );

    testWidgets(
      'meeting preferences in Settings drive the finder and can be updated there or from the dialog',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        Future<void> tapVisible(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        Future<void> tapKey(Key key) => tapVisible(find.byKey(key));

        await tester.tap(find.text('Settings & appearance'));
        await tester.pumpAndSettle();

        expect(find.text('Meeting preferences'), findsOneWidget);
        expect(find.textContaining('Find a time uses these'), findsOneWidget);
        expect(
          find.byKey(const Key('settings-meeting-duration-30')),
          findsOneWidget,
        );

        await tapKey(const Key('settings-meeting-duration-45'));
        await tapKey(const Key('settings-meeting-window-14'));

        await tapKey(const Key('settings-meeting-start-hour'));
        await tapVisible(
          find.byKey(const Key('settings-meeting-start-hour-option-10')),
        );
        await tapKey(const Key('settings-meeting-end-hour'));
        await tapVisible(
          find.byKey(const Key('settings-meeting-end-hour-option-16')),
        );

        await tapKey(const Key('settings-meeting-time-of-day-afternoon'));
        await tapKey(const Key('settings-meeting-buffer-15'));
        await tapKey(const Key('settings-meeting-weekdays-only'));

        const saved = MeetingPreferences(
          durationMinutes: 45,
          daysAhead: 14,
          dayStartHour: 10,
          dayEndHour: 16,
          weekdaysOnly: false,
          bufferMinutes: 15,
          timeOfDay: MeetingTimeOfDay.afternoon,
        );
        expect(controller.meetingPreferences, saved);
        expect(find.byKey(const Key('settings-meeting-reset')), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('find-time-button')));
        await tester.pumpAndSettle();
        expect(find.byType(FindMeetingTimeDialog), findsOneWidget);

        final query = saved.toQuery();
        final slots = controller.findMeetingSlots(query);
        expect(countLabel(tester), '${slots.length} slots');
        expect(
          find.text(
            'Next 14 days · 45 min · 10 AM–4 PM · 15 min buffer · Afternoon focus',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Ranked around your afternoon preference, breathing room and how soon they are.',
          ),
          findsOneWidget,
        );

        final suggestions = controller.suggestedMeetingSlots(query);
        expect(suggestions, hasLength(3));
        expect(suggestions.first.slot.start.hour, greaterThanOrEqualTo(13));
        for (final suggestion in suggestions) {
          expect(
            find.byKey(Key(suggestionKey(suggestion.slot.start))),
            findsOneWidget,
          );
          expect(suggestion.slot.duration, const Duration(minutes: 45));
          expect(suggestion.slot.start.hour, inInclusiveRange(10, 16));
        }

        // The finder opens already matching the saved defaults.
        final saveButton = find.byKey(const Key('meeting-save-preferences'));
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        expect(tester.widget<TextButton>(saveButton).onPressed, isNull);
        expect(find.text('Saved as your meeting defaults.'), findsOneWidget);

        // A per-search tweak can be kept for next time with one tap.
        await tapKey(const Key('meeting-duration-30'));
        expect(tester.widget<TextButton>(saveButton).onPressed, isNotNull);
        await tapVisible(saveButton);
        expect(controller.meetingPreferences.durationMinutes, 30);
        expect(controller.meetingPreferences.daysAhead, 14);
        expect(controller.meetingPreferences.dayStartHour, 10);
        expect(controller.meetingPreferences.dayEndHour, 16);
        expect(controller.meetingPreferences.bufferMinutes, 15);
        expect(
          controller.meetingPreferences.timeOfDay,
          MeetingTimeOfDay.afternoon,
        );
        expect(controller.meetingPreferences.weekdaysOnly, isFalse);
        expect(tester.widget<TextButton>(saveButton).onPressed, isNull);

        // Reopening uses the updated saved length.
        await tester.tap(find.byKey(const Key('meeting-dialog-close')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('find-time-button')));
        await tester.pumpAndSettle();
        final reopenedQuery = controller.meetingPreferences.toQuery();
        expect(
          countLabel(tester),
          '${controller.findMeetingSlots(reopenedQuery).length} slots',
        );
        expect(
          find.text(
            'Next 14 days · 30 min · 10 AM–4 PM · 15 min buffer · Afternoon focus',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('phone can reach and use meeting preferences in Settings', (
      tester,
    ) async {
      final controller = await _pumpApp(tester, size: const Size(390, 844));

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      final title = find.text('Meeting preferences');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);

      final morning = find.byKey(
        const Key('settings-meeting-time-of-day-morning'),
      );
      await tester.ensureVisible(morning);
      await tester.pumpAndSettle();
      await tester.tap(morning);
      await tester.pumpAndSettle();
      expect(controller.meetingPreferences.timeOfDay, MeetingTimeOfDay.morning);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('find-time-button')));
      await tester.pumpAndSettle();
      expect(find.byType(FindMeetingTimeDialog), findsOneWidget);
      expect(
        find.text('Next 7 days · 30 min · 9 AM–5 PM · Morning focus'),
        findsOneWidget,
      );
      final suggestions = controller.suggestedMeetingSlots(
        controller.meetingPreferences.toQuery(),
      );
      expect(suggestions, hasLength(3));
      expect(
        find.byKey(Key(suggestionKey(suggestions.first.slot.start))),
        findsOneWidget,
      );
    });

    testWidgets(
      'empty state recovers with a longer window and working hours apply',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));
        controller.addEvent(
          CalendarEvent(
            id: 'offsite',
            title: 'Team offsite',
            start: DateTime(2026, 12, 29),
            end: DateTime(2027, 1, 5),
            allDay: true,
            categoryId: 'work',
            createdAt: _fixedNow,
            updatedAt: _fixedNow,
          ),
        );
        await tester.pumpAndSettle();

        // Trigger the finder with the keyboard shortcut.
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
        await tester.pumpAndSettle();
        expect(find.byType(FindMeetingTimeDialog), findsOneWidget);

        expect(find.byKey(const Key('meeting-empty-state')), findsOneWidget);
        expect(find.text('No clear slots found'), findsOneWidget);
        expect(countLabel(tester), '0 slots');

        // Extending the window past the offsite brings slots back.
        await tester.tap(find.byKey(const Key('meeting-days-14')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('meeting-empty-state')), findsNothing);
        final expected = controller.findMeetingSlots(
          const MeetingSlotQuery(daysAhead: 14),
        );
        expect(expected.first.start, DateTime(2027, 1, 5, 9));
        expect(countLabel(tester), '${expected.length} slots');

        // Narrow the day from 9 AM to 10 AM–5 PM.
        await tester.tap(find.byKey(const Key('meeting-start-hour')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('meeting-start-hour-option-10')));
        await tester.pumpAndSettle();
        expect(find.text('Next 14 days · 30 min · 10 AM–5 PM'), findsOneWidget);
        // Quarterly planning already fills 10:00–12:00 on 5 Jan, so noon is
        // the first clear start once the day begins at 10 AM.
        final laterSlots = controller.findMeetingSlots(
          const MeetingSlotQuery(daysAhead: 14, dayStartMinutes: 10 * 60),
        );
        expect(laterSlots.first.start, DateTime(2027, 1, 5, 12));
        expect(countLabel(tester), '${laterSlots.length} slots');
        expect(
          find.byKey(Key(slotKey(DateTime(2027, 1, 5, 12)))),
          findsOneWidget,
        );
        expect(find.byKey(Key(slotKey(DateTime(2027, 1, 5, 9)))), findsNothing);
        expect(
          find.byKey(Key(slotKey(DateTime(2027, 1, 5, 10)))),
          findsNothing,
        );

        // Closing leaves the calendar untouched.
        await tester.tap(find.byKey(const Key('meeting-dialog-close')));
        await tester.pumpAndSettle();
        expect(find.byType(FindMeetingTimeDialog), findsNothing);
        expect(controller.eventById('offsite'), isNotNull);
        expect(
          controller.events.any((event) => event.title == 'Meeting'),
          isFalse,
        );
      },
    );

    testWidgets('phone finds a time and books the earliest slot', (
      tester,
    ) async {
      final controller = await _pumpApp(tester, size: const Size(390, 844));

      final findButton = find.byKey(const Key('find-time-button'));
      expect(findButton, findsOneWidget);
      await tester.tap(findButton);
      await tester.pumpAndSettle();
      expect(find.byType(FindMeetingTimeDialog), findsOneWidget);
      expect(find.byKey(const Key('meeting-suggestions')), findsOneWidget);
      expect(find.text('Suggested for you'), findsOneWidget);

      final expected = controller.findMeetingSlots(const MeetingSlotQuery());
      expect(expected, isNotEmpty);
      expect(countLabel(tester), '${expected.length} slots');

      final slot = expected.first;
      expect(slot.start, DateTime(2026, 12, 29, 10, 45));
      final tile = find.byKey(Key(slotKey(slot.start)));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(FindMeetingTimeDialog), findsNothing);
      expect(find.text('Create event'), findsOneWidget);
      final titleField = tester.widget<TextFormField>(
        find.byType(TextFormField).first,
      );
      expect(titleField.controller!.text, 'Meeting');

      await tester.ensureVisible(find.text('Create event'));
      await tester.tap(find.text('Create event'));
      await tester.pumpAndSettle();
      final created = controller.events.singleWhere(
        (event) => event.title == 'Meeting',
      );
      expect(created.start, slot.start);
      expect(created.end, slot.end);
      expect(find.text('Event created'), findsOneWidget);
    });
  });

  group('automatic focus time', () {
    String focusSuggestionKey(DateTime start) {
      String two(int value) => value.toString().padLeft(2, '0');
      return 'focus-suggestion-${start.year}${two(start.month)}${two(start.day)}-'
          '${two(start.hour)}${two(start.minute)}';
    }

    String planCount(WidgetTester tester) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(const Key('focus-plan-count')),
            matching: find.byType(Text),
          ),
        )
        .data!;

    int focusEventCount(CalendarController controller) => controller.events
        .where((event) => event.categoryId == focusCategoryId)
        .length;

    testWidgets(
      'desktop previews, applies, repeats and undoes auto-scheduled focus blocks',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));
        expect(find.byKey(const Key('focus-time-button')), findsOneWidget);
        expect(find.byKey(const Key('sidebar-focus-button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('sidebar-focus-button')));
        await tester.pumpAndSettle();
        expect(find.byType(FocusScheduleDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(FocusScheduleDialog),
            matching: find.text('Auto-schedule focus'),
          ),
          findsOneWidget,
        );
        expect(find.text('Your focus week'), findsOneWidget);
        expect(
          find.text(
            'Next 7 days · 90 min · 9 AM–5 PM · 15 min buffer · Morning focus',
          ),
          findsOneWidget,
        );

        final plan = controller.planFocusTime();
        expect(plan.existingBlocks, 2);
        expect(plan.suggestions, hasLength(2));
        expect(planCount(tester), '4 of 4 planned');
        for (final suggestion in plan.suggestions) {
          expect(
            find.byKey(Key(focusSuggestionKey(suggestion.slot.start))),
            findsOneWidget,
          );
        }
        expect(find.text('Add 2 focus blocks'), findsOneWidget);

        // Deselecting a card updates both the goal count and the apply label.
        final firstCard = find.byKey(
          Key(focusSuggestionKey(plan.suggestions.first.slot.start)),
        );
        await tester.ensureVisible(firstCard);
        await tester.pumpAndSettle();
        await tester.tap(firstCard);
        await tester.pumpAndSettle();
        expect(planCount(tester), '3 of 4 planned');
        expect(find.text('Add 1 focus block'), findsOneWidget);
        await tester.tap(firstCard);
        await tester.pumpAndSettle();
        expect(planCount(tester), '4 of 4 planned');
        expect(find.text('Add 2 focus blocks'), findsOneWidget);

        final applyButton = find.byKey(const Key('focus-apply-button'));
        await tester.ensureVisible(applyButton);
        await tester.pumpAndSettle();
        await tester.tap(applyButton);
        await tester.pumpAndSettle();

        expect(find.byType(FocusScheduleDialog), findsNothing);
        expect(focusEventCount(controller), 4);
        for (final suggestion in plan.suggestions) {
          final event = controller.eventById(
            focusBlockId(suggestion.slot.start),
          );
          expect(event, isNotNull);
          expect(event!.title, focusBlockTitle);
          expect(event.description, focusBlockDescription);
          expect(event.categoryId, focusCategoryId);
          expect(event.connectionId, isNull);
          expect(event.start, suggestion.slot.start);
          expect(event.end, suggestion.slot.end);
        }
        expect(find.byKey(const Key('focus-added-snackbar')), findsOneWidget);
        expect(find.text('2 focus blocks added to Focus'), findsOneWidget);

        // Undo removes exactly the added blocks.
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(focusEventCount(controller), 2);

        // Applying again then reopening shows the weekly goal is complete.
        await tester.tap(find.byKey(const Key('focus-time-button')));
        await tester.pumpAndSettle();
        final applyAgain = find.byKey(const Key('focus-apply-button'));
        await tester.ensureVisible(applyAgain);
        await tester.pumpAndSettle();
        await tester.tap(applyAgain);
        await tester.pumpAndSettle();
        expect(focusEventCount(controller), 4);

        await tester.tap(find.byKey(const Key('focus-time-button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('focus-goal-met')), findsOneWidget);
        expect(find.text('Focus week covered'), findsOneWidget);
        expect(planCount(tester), '4/4 planned');
        expect(find.byKey(const Key('focus-apply-button')), findsNothing);

        // Raising the goal in the dialog only previews more blocks.
        await tester.tap(find.byKey(const Key('focus-blocks-5')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('focus-goal-met')), findsNothing);
        final higherPlan = controller.planFocusTime(
          controller.focusPreferences.copyWith(blocksPerWeek: 5),
        );
        expect(higherPlan.suggestions, hasLength(1));
        expect(
          find.byKey(
            Key(focusSuggestionKey(higherPlan.suggestions.single.slot.start)),
          ),
          findsOneWidget,
        );
        expect(find.text('Add 1 focus block'), findsOneWidget);

        await tester.tap(find.byKey(const Key('focus-dialog-close')));
        await tester.pumpAndSettle();
        expect(controller.focusPreferences, FocusPreferences.defaults);
        expect(focusEventCount(controller), 4);
      },
    );

    testWidgets(
      'focus preferences in Settings drive the scheduler and can be saved from the dialog',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));

        Future<void> tapVisible(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        Future<void> tapKey(Key key) => tapVisible(find.byKey(key));

        await tester.tap(find.text('Settings & appearance'));
        await tester.pumpAndSettle();

        // The toolbar button and the Settings card both say "Focus time".
        expect(find.text('Focus time'), findsWidgets);
        expect(
          find.textContaining('Auto-schedule finds clear runs'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('settings-focus-minutes-90')),
          findsOneWidget,
        );

        await tapKey(const Key('settings-focus-minutes-60'));
        await tapKey(const Key('settings-focus-blocks-3'));
        await tapKey(const Key('settings-focus-start-hour'));
        await tapVisible(
          find.byKey(const Key('settings-focus-start-hour-option-10')),
        );
        await tapKey(const Key('settings-focus-end-hour'));
        await tapVisible(
          find.byKey(const Key('settings-focus-end-hour-option-16')),
        );
        await tapKey(const Key('settings-focus-time-of-day-afternoon'));
        await tapKey(const Key('settings-focus-buffer-0'));
        await tapKey(const Key('settings-focus-weekdays-only'));

        const saved = FocusPreferences(
          blockMinutes: 60,
          blocksPerWeek: 3,
          dayStartHour: 10,
          dayEndHour: 16,
          weekdaysOnly: false,
          bufferMinutes: 0,
          timeOfDay: MeetingTimeOfDay.afternoon,
        );
        expect(controller.focusPreferences, saved);
        expect(find.byKey(const Key('settings-focus-reset')), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('focus-time-button')));
        await tester.pumpAndSettle();
        expect(find.byType(FocusScheduleDialog), findsOneWidget);
        expect(
          find.text('Next 7 days · 1 hour · 10 AM–4 PM · Afternoon focus'),
          findsOneWidget,
        );

        final plan = controller.planFocusTime();
        expect(plan.existingBlocks, 2);
        expect(plan.suggestions, hasLength(1));
        final suggestion = plan.suggestions.single;
        expect(suggestion.slot.duration, const Duration(minutes: 60));
        expect(suggestion.slot.start.hour, greaterThanOrEqualTo(10));
        expect(
          suggestion.slot.end.isAfter(
            DateTime(
              suggestion.slot.end.year,
              suggestion.slot.end.month,
              suggestion.slot.end.day,
              16,
            ),
          ),
          isFalse,
        );
        expect(
          find.byKey(Key(focusSuggestionKey(suggestion.slot.start))),
          findsOneWidget,
        );

        // The dialog opens with saved defaults and lets one-off tweaks be kept.
        final saveButton = find.byKey(const Key('focus-save-preferences'));
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        expect(tester.widget<TextButton>(saveButton).onPressed, isNull);
        expect(find.text('Saved as your focus defaults.'), findsOneWidget);

        await tapKey(const Key('focus-block-minutes-45'));
        expect(tester.widget<TextButton>(saveButton).onPressed, isNotNull);
        await tapVisible(saveButton);
        expect(controller.focusPreferences.blockMinutes, 45);
        expect(controller.focusPreferences.blocksPerWeek, 3);
        expect(controller.focusPreferences.dayStartHour, 10);
        expect(controller.focusPreferences.dayEndHour, 16);
        expect(controller.focusPreferences.bufferMinutes, 0);
        expect(
          controller.focusPreferences.timeOfDay,
          MeetingTimeOfDay.afternoon,
        );
        expect(controller.focusPreferences.weekdaysOnly, isFalse);
        expect(tester.widget<TextButton>(saveButton).onPressed, isNull);

        await tester.tap(find.byKey(const Key('focus-dialog-close')));
        await tester.pumpAndSettle();

        // Settings can restore the defaults in one tap.
        await tester.tap(find.text('Settings & appearance'));
        await tester.pumpAndSettle();
        await tapKey(const Key('settings-focus-reset'));
        expect(controller.focusPreferences, FocusPreferences.defaults);
        expect(find.byKey(const Key('settings-focus-reset')), findsNothing);
      },
    );

    testWidgets('phone can adjust focus preferences and schedule focus blocks', (
      tester,
    ) async {
      final controller = await _pumpApp(tester, size: const Size(390, 844));
      expect(find.byKey(const Key('focus-time-button')), findsOneWidget);

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      final title = find.text('Focus time');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);

      final afternoon = find.byKey(
        const Key('settings-focus-time-of-day-afternoon'),
      );
      await tester.ensureVisible(afternoon);
      await tester.pumpAndSettle();
      await tester.tap(afternoon);
      await tester.pumpAndSettle();
      expect(controller.focusPreferences.timeOfDay, MeetingTimeOfDay.afternoon);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('focus-time-button')));
      await tester.pumpAndSettle();
      expect(find.byType(FocusScheduleDialog), findsOneWidget);
      expect(
        find.text(
          'Next 7 days · 90 min · 9 AM–5 PM · 15 min buffer · Afternoon focus',
        ),
        findsOneWidget,
      );

      final plan = controller.planFocusTime();
      expect(plan.existingBlocks, 2);
      expect(plan.suggestions, hasLength(2));
      final card = find.byKey(
        Key(focusSuggestionKey(plan.suggestions.last.slot.start)),
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);

      final apply = find.byKey(const Key('focus-apply-button'));
      await tester.ensureVisible(apply);
      await tester.pumpAndSettle();
      await tester.tap(apply);
      await tester.pumpAndSettle();
      expect(find.byType(FocusScheduleDialog), findsNothing);
      expect(focusEventCount(controller), 4);
      expect(find.text('2 focus blocks added to Focus'), findsOneWidget);
    });

    testWidgets(
      'focus dialog explains an empty week and recovers when weekends open up',
      (tester) async {
        final controller = await _pumpApp(tester, size: const Size(1440, 900));
        for (var offset = 0; offset < 7; offset++) {
          final start = DateTime(2026, 12, 29 + offset);
          if (start.weekday >= DateTime.saturday) continue;
          controller.addEvent(
            CalendarEvent(
              id: 'busy_day_$offset',
              title: 'Busy day',
              start: start,
              end: DateTime(2026, 12, 30 + offset),
              allDay: true,
              categoryId: 'work',
              createdAt: _fixedNow,
              updatedAt: _fixedNow,
            ),
          );
        }
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        await tester.pumpAndSettle();
        expect(find.byType(FocusScheduleDialog), findsOneWidget);
        expect(find.byKey(const Key('focus-empty-state')), findsOneWidget);
        expect(find.text('No clear focus blocks found'), findsOneWidget);
        expect(find.byKey(const Key('focus-apply-button')), findsNothing);

        // Opening the weekend makes room for the remaining two blocks.
        final weekdaysOnly = find.byKey(const Key('focus-weekdays-only'));
        await tester.ensureVisible(weekdaysOnly);
        await tester.pumpAndSettle();
        await tester.tap(weekdaysOnly);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('focus-empty-state')), findsNothing);
        final openPlan = controller.planFocusTime(
          controller.focusPreferences.copyWith(weekdaysOnly: false),
        );
        expect(openPlan.suggestions, hasLength(2));
        for (final suggestion in openPlan.suggestions) {
          expect(
            suggestion.slot.start.weekday,
            greaterThanOrEqualTo(DateTime.saturday),
          );
          expect(
            find.byKey(Key(focusSuggestionKey(suggestion.slot.start))),
            findsOneWidget,
          );
        }
        expect(find.byKey(const Key('focus-apply-button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('focus-dialog-close')));
        await tester.pumpAndSettle();
        expect(focusEventCount(controller), 2);
        expect(controller.focusPreferences, FocusPreferences.defaults);
      },
    );
  });

  group('authentication', () {
    testWidgets(
      'first launch shows sign up, validates, then opens the dashboard',
      (tester) async {
        final calendarStorage = InMemoryCalendarStorage();
        final authStorage = InMemoryAuthStorage();
        final auth = await _pumpAuthApp(
          tester,
          size: const Size(1440, 900),
          storage: calendarStorage,
          authStorage: authStorage,
        );

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(find.byType(Sidebar), findsNothing);
        expect(find.text('Create your account.'), findsOneWidget);
        expect(find.text('Make room for'), findsNothing);
        // The hero headline is a rich text span.
        expect(find.textContaining('Make room for'), findsOneWidget);

        // Submitting an empty form keeps us on the auth screen with guidance.
        await tester.tap(find.byKey(const Key('auth-submit')));
        await tester.pumpAndSettle();
        expect(find.text('Enter your name.'), findsOneWidget);
        expect(find.text('Enter your email address.'), findsOneWidget);
        expect(find.text('Enter your password.'), findsOneWidget);
        expect(find.text('Confirm your password.'), findsOneWidget);
        expect(auth.isAuthenticated, isFalse);

        await tester.enterText(
          find.byKey(const Key('auth-name')),
          'Alex Morgan',
        );
        await tester.enterText(
          find.byKey(const Key('auth-email')),
          'alex@example.com',
        );
        await tester.enterText(
          find.byKey(const Key('auth-password')),
          'craft1234',
        );
        await tester.enterText(
          find.byKey(const Key('auth-confirm')),
          'craft1234',
        );
        await tester.tap(find.byKey(const Key('auth-submit')));
        await tester.pumpAndSettle();

        expect(auth.isAuthenticated, isTrue);
        expect(auth.currentUser!.name, 'Alex Morgan');
        expect(find.byType(AuthScreen), findsNothing);
        expect(find.byType(Sidebar), findsOneWidget);
        expect(find.byType(MonthView), findsOneWidget);
        expect(find.text('Welcome to CalendarCraft, Alex!'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Sidebar),
            matching: find.text('Alex Morgan'),
          ),
          findsOneWidget,
        );
        expect(authStorage.data, isNotNull);
        expect(authStorage.data, isNot(contains('craft1234')));
        expect(calendarStorage.data, isNotNull);
      },
    );

    testWidgets(
      'account menu signs out, rejects a bad password, then signs back in',
      (tester) async {
        final authStorage = InMemoryAuthStorage();
        final auth = await _signedInAuth(storage: authStorage);
        await _pumpApp(
          tester,
          size: const Size(1440, 900),
          authController: auth,
        );

        await tester.tap(find.byKey(const Key('account-menu-button')));
        await tester.pumpAndSettle();
        // The account also appears in the sidebar footer, so use findsWidgets.
        expect(find.text('Casey Carter'), findsWidgets);
        expect(find.text('casey@example.com'), findsWidgets);
        expect(find.text('Settings & appearance'), findsWidgets);
        expect(find.text('Sign out'), findsOneWidget);

        // Cancelling the confirmation keeps the session intact.
        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();
        expect(find.text('Sign out of CalendarCraft?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(auth.isAuthenticated, isTrue);
        expect(find.byType(CalendarShell), findsOneWidget);

        await tester.tap(find.byKey(const Key('account-menu-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
        await tester.pumpAndSettle();

        expect(auth.isAuthenticated, isFalse);
        expect(find.byType(AuthScreen), findsOneWidget);
        expect(find.byType(CalendarShell), findsNothing);
        expect(find.text('Welcome back.'), findsOneWidget);
        expect(find.text('You have been signed out'), findsOneWidget);
        final emailField = tester.widget<TextFormField>(
          find.byKey(const Key('auth-email')),
        );
        expect(emailField.controller!.text, 'casey@example.com');

        // A wrong password shows an inline error instead of signing in.
        await tester.enterText(
          find.byKey(const Key('auth-password')),
          'wrongpass1',
        );
        await tester.tap(find.byKey(const Key('auth-submit')));
        await tester.pumpAndSettle();
        expect(find.text('Email or password is incorrect.'), findsOneWidget);
        expect(auth.isAuthenticated, isFalse);
        expect(find.byType(AuthScreen), findsOneWidget);

        // The right password returns to the dashboard.
        await tester.enterText(
          find.byKey(const Key('auth-password')),
          'craft1234',
        );
        await tester.tap(find.byKey(const Key('auth-submit')));
        await tester.pumpAndSettle();
        expect(auth.isAuthenticated, isTrue);
        expect(find.byType(CalendarShell), findsOneWidget);
        expect(find.byType(MonthView), findsOneWidget);
        expect(find.text('Welcome back, Casey!'), findsOneWidget);
      },
    );

    testWidgets('phone shows the auth switch and signs out from Settings', (
      tester,
    ) async {
      final auth = await _pumpAuthApp(tester, size: const Size(390, 844));

      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.text('Create your account.'), findsOneWidget);
      // Switching to sign in and back works without leaving the screen.
      await tester.tap(find.byKey(const Key('auth-mode-signin')));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back.'), findsOneWidget);
      expect(find.byKey(const Key('auth-name')), findsNothing);
      expect(find.byKey(const Key('auth-remember')), findsOneWidget);
      await tester.tap(find.byKey(const Key('auth-mode-signup')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auth-name')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('auth-name')),
        'Jamie Rivera',
      );
      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'jamie@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        'studio5678',
      );
      await tester.enterText(
        find.byKey(const Key('auth-confirm')),
        'studio5678',
      );
      await tester.ensureVisible(find.byKey(const Key('auth-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('auth-submit')));
      await tester.pumpAndSettle();

      expect(auth.isAuthenticated, isTrue);
      expect(find.byType(MobileMonthView), findsOneWidget);
      expect(find.byType(AuthScreen), findsNothing);

      // Let the welcome snack bar clear, then open Settings from bottom nav.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Jamie Rivera'), findsOneWidget);
      expect(find.text('jamie@example.com'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-sign-out')));
      await tester.pumpAndSettle();
      expect(find.text('Sign out of CalendarCraft?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
      await tester.pumpAndSettle();

      expect(auth.isAuthenticated, isFalse);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.text('Welcome back.'), findsOneWidget);
      expect(find.text('Account'), findsNothing);
      expect(find.byKey(const Key('auth-email')), findsOneWidget);
    });
  });
}
