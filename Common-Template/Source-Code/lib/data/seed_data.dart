import '../models/calendar_event.dart';
import '../utils/calendar_utils.dart';

/// Builds a thoughtful set of sample events around the current week so the
/// calendar feels alive on first launch. Users can reset this sample at any
/// time from Settings.
List<CalendarEvent> buildSeedEvents(DateTime now) {
  final today = dateOnly(now);
  final monday = startOfWeek(today, DateTime.monday);
  final stamp = now.subtract(const Duration(minutes: 12));

  DateTime week(int weekday, int hour, int minute) {
    final offset = weekday - DateTime.monday;
    return DateTime(
      monday.year,
      monday.month,
      monday.day + offset,
      hour,
      minute,
    );
  }

  DateTime offset(int days, int hour, int minute) {
    return DateTime(
      monday.year,
      monday.month,
      monday.day + days,
      hour,
      minute,
    );
  }

  CalendarEvent event({
    required String id,
    required String title,
    required DateTime start,
    required DateTime end,
    required String categoryId,
    String description = '',
    String location = '',
    bool allDay = false,
    Recurrence recurrence = Recurrence.none,
    int? reminderMinutes,
  }) {
    return CalendarEvent(
      id: id,
      title: title,
      description: description,
      location: location,
      start: start,
      end: end,
      allDay: allDay,
      categoryId: categoryId,
      recurrence: recurrence,
      reminderMinutes: reminderMinutes,
      createdAt: stamp,
      updatedAt: stamp,
    );
  }

  final nextMonthStart = DateTime(today.year, today.month + 1, 1, 18);

  return [
    // ── This week ──────────────────────────────────────────────────────────
    event(
      id: 'seed_standup',
      title: 'Team standup',
      start: week(DateTime.monday, 9, 30),
      end: week(DateTime.monday, 10, 0),
      categoryId: 'work',
      location: 'Studio A · Video call',
      description:
          'Quick sync on priorities, blockers and what ships this week.',
      recurrence: Recurrence.weekly,
      reminderMinutes: 10,
    ),
    event(
      id: 'seed_design_review',
      title: 'Design review — CalendarCraft',
      start: week(DateTime.monday, 11, 0),
      end: week(DateTime.monday, 12, 15),
      categoryId: 'work',
      location: 'Design studio',
      description:
          'Walk through the month grid, event sheet and dark theme. Bring fresh eyes and honest notes.',
      reminderMinutes: 30,
    ),
    event(
      id: 'seed_lunch_maya',
      title: 'Lunch with Maya',
      start: week(DateTime.monday, 13, 0),
      end: week(DateTime.monday, 14, 0),
      categoryId: 'social',
      location: 'Fern & Field Café',
      description: 'Catch up over the seasonal grain bowl.',
      reminderMinutes: 10,
    ),
    event(
      id: 'seed_yoga',
      title: 'Yoga flow',
      start: week(DateTime.monday, 18, 30),
      end: week(DateTime.monday, 19, 30),
      categoryId: 'health',
      location: 'Willow Yoga Studio',
      description: 'Slow flow — mat and towel are in the car.',
      reminderMinutes: 30,
    ),
    event(
      id: 'seed_run_tue',
      title: 'Morning run',
      start: week(DateTime.tuesday, 7, 0),
      end: week(DateTime.tuesday, 7, 45),
      categoryId: 'health',
      location: 'Riverside loop',
      recurrence: Recurrence.weekly,
    ),
    event(
      id: 'seed_product_sync',
      title: 'Product sync',
      start: week(DateTime.tuesday, 10, 0),
      end: week(DateTime.tuesday, 10, 45),
      categoryId: 'work',
      location: 'Huddle room',
      description: 'Review the roadmap bets and unblock the build team.',
      reminderMinutes: 10,
    ),
    event(
      id: 'seed_print_studio',
      title: 'Call with print studio',
      start: week(DateTime.tuesday, 16, 0),
      end: week(DateTime.tuesday, 16, 30),
      categoryId: 'work',
      location: 'Phone',
      reminderMinutes: 10,
    ),
    event(
      id: 'seed_deep_work',
      title: 'Deep work · Q1 roadmap',
      start: week(DateTime.wednesday, 9, 0),
      end: week(DateTime.wednesday, 11, 0),
      categoryId: 'focus',
      location: 'Focus room',
      description:
          'Phone away, notifications off. Shape the three big bets for next quarter.',
      reminderMinutes: 60,
    ),
    event(
      id: 'seed_lunch_learn',
      title: 'Lunch & learn: Type as craft',
      start: week(DateTime.wednesday, 12, 30),
      end: week(DateTime.wednesday, 13, 30),
      categoryId: 'work',
      location: 'Studio kitchen',
    ),
    event(
      id: 'seed_maya_birthday',
      title: "Maya's birthday",
      start: week(DateTime.wednesday, 0, 0),
      end: offset(3, 0, 0),
      categoryId: 'social',
      allDay: true,
      description: 'Order the almond cake before Wednesday and pick up a card.',
      reminderMinutes: 1440,
    ),
    event(
      id: 'seed_coffee_maya',
      title: 'Coffee with Maya',
      start: week(DateTime.wednesday, 15, 30),
      end: week(DateTime.wednesday, 16, 15),
      categoryId: 'social',
      location: 'Brew Lab',
    ),
    event(
      id: 'seed_client_present',
      title: 'Client presentation',
      start: week(DateTime.thursday, 14, 0),
      end: week(DateTime.thursday, 15, 0),
      categoryId: 'work',
      location: 'Boardroom',
      description: 'Present the final direction and next-step timeline.',
      reminderMinutes: 60,
    ),
    event(
      id: 'seed_pottery',
      title: 'Pottery class',
      start: week(DateTime.thursday, 17, 30),
      end: week(DateTime.thursday, 19, 0),
      categoryId: 'personal',
      location: 'Clay House Studio',
      reminderMinutes: 30,
    ),
    event(
      id: 'seed_run_thu',
      title: 'Morning run',
      start: week(DateTime.thursday, 7, 0),
      end: week(DateTime.thursday, 7, 45),
      categoryId: 'health',
      location: 'Riverside loop',
      recurrence: Recurrence.weekly,
    ),
    event(
      id: 'seed_weekly_demo',
      title: 'Weekly demo',
      start: week(DateTime.friday, 11, 0),
      end: week(DateTime.friday, 11, 45),
      categoryId: 'work',
      location: 'Studio A · Video call',
    ),
    event(
      id: 'seed_weekly_wrap',
      title: 'Weekly wrap-up',
      start: week(DateTime.friday, 16, 0),
      end: week(DateTime.friday, 16, 45),
      categoryId: 'work',
      location: 'Desk',
      description: 'Inbox to zero, update tasks and set up Monday.',
      recurrence: Recurrence.weekly,
      reminderMinutes: 10,
    ),
    event(
      id: 'seed_dinner',
      title: 'Dinner with friends',
      start: week(DateTime.friday, 19, 30),
      end: week(DateTime.friday, 21, 30),
      categoryId: 'social',
      location: 'Osteria Nova',
      reminderMinutes: 60,
    ),
    event(
      id: 'seed_market',
      title: 'Farmers market',
      start: week(DateTime.saturday, 10, 0),
      end: week(DateTime.saturday, 11, 0),
      categoryId: 'personal',
      location: 'Riverside Square',
    ),
    event(
      id: 'seed_portfolio',
      title: 'Portfolio refresh',
      start: week(DateTime.saturday, 11, 30),
      end: week(DateTime.saturday, 13, 30),
      categoryId: 'focus',
      location: 'Home studio',
      description: 'Swap in two recent case studies and tighten the about page.',
    ),
    event(
      id: 'seed_brunch',
      title: 'Sunday brunch',
      start: week(DateTime.sunday, 11, 0),
      end: week(DateTime.sunday, 12, 30),
      categoryId: 'social',
      location: 'Maple & Co.',
    ),
    event(
      id: 'seed_plan_week',
      title: 'Plan the week ahead',
      start: week(DateTime.sunday, 17, 0),
      end: week(DateTime.sunday, 17, 45),
      categoryId: 'personal',
      location: 'Home',
      description:
          'Review the calendar, pick three priorities and leave breathing room.',
      recurrence: Recurrence.weekly,
      reminderMinutes: 10,
    ),

    // ── Next week & beyond ─────────────────────────────────────────────────
    event(
      id: 'seed_dentist',
      title: 'Dentist appointment',
      start: offset(7, 8, 30),
      end: offset(7, 9, 15),
      categoryId: 'health',
      location: 'Bright Smile Dental',
      reminderMinutes: 1440,
    ),
    event(
      id: 'seed_quarterly',
      title: 'Quarterly planning',
      start: offset(8, 10, 0),
      end: offset(8, 12, 0),
      categoryId: 'work',
      location: 'Boardroom',
      description: 'Set goals, owners and success measures for the quarter.',
      reminderMinutes: 30,
    ),
    event(
      id: 'seed_one_on_one',
      title: '1:1 with Jordan',
      start: offset(9, 15, 0),
      end: offset(9, 15, 30),
      categoryId: 'work',
      location: 'Coffee bar',
    ),
    event(
      id: 'seed_climbing',
      title: 'Bouldering session',
      start: offset(12, 9, 30),
      end: offset(12, 11, 0),
      categoryId: 'health',
      location: 'Summit Climbing Gym',
    ),
    event(
      id: 'seed_winter_getaway',
      title: 'Winter getaway',
      start: offset(11, 0, 0),
      end: offset(15, 0, 0),
      categoryId: 'personal',
      allDay: true,
      description: 'Cabin by the lake — pack warm socks, books and the film camera.',
      reminderMinutes: 1440,
    ),
    event(
      id: 'seed_budget_review',
      title: 'Monthly budget review',
      start: nextMonthStart,
      end: nextMonthStart.add(const Duration(hours: 1)),
      categoryId: 'personal',
      recurrence: Recurrence.monthly,
      reminderMinutes: 30,
    ),

    // ── A little recent history ────────────────────────────────────────────
    event(
      id: 'seed_retro',
      title: 'Monthly retro',
      start: offset(-10, 10, 0),
      end: offset(-10, 11, 0),
      categoryId: 'work',
      location: 'Studio A',
    ),
    event(
      id: 'seed_book_club',
      title: 'Book club',
      start: offset(-9, 16, 0),
      end: offset(-9, 17, 30),
      categoryId: 'social',
      location: 'Turning Pages Bookshop',
    ),
  ];
}
