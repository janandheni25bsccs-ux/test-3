import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/calendar_utils.dart';

/// Primary calendar layouts available from the sidebar, top bar and bottom nav.
enum CalendarViewMode { month, week, day, agenda }

extension CalendarViewModeX on CalendarViewMode {
  String get label {
    switch (this) {
      case CalendarViewMode.month:
        return 'Month';
      case CalendarViewMode.week:
        return 'Week';
      case CalendarViewMode.day:
        return 'Day';
      case CalendarViewMode.agenda:
        return 'Agenda';
    }
  }

  IconData get icon {
    switch (this) {
      case CalendarViewMode.month:
        return Icons.calendar_view_month_rounded;
      case CalendarViewMode.week:
        return Icons.view_week_outlined;
      case CalendarViewMode.day:
        return Icons.calendar_today_outlined;
      case CalendarViewMode.agenda:
        return Icons.view_agenda_outlined;
    }
  }

  String get shortcutHint {
    switch (this) {
      case CalendarViewMode.month:
        return 'M';
      case CalendarViewMode.week:
        return 'W';
      case CalendarViewMode.day:
        return 'D';
      case CalendarViewMode.agenda:
        return 'A';
    }
  }

  static CalendarViewMode fromName(String? name) {
    return CalendarViewMode.values.firstWhere(
      (mode) => mode.name == name,
      orElse: () => CalendarViewMode.month,
    );
  }
}

String monthYearLabel(DateTime date) => DateFormat('MMMM yyyy').format(date);

String weekdayShortLabel(DateTime date) => DateFormat('EEE').format(date);

String monthShortLabel(DateTime date) => DateFormat('MMM').format(date);

String fullDateLabel(DateTime date, {bool includeYear = false}) {
  return DateFormat(includeYear ? 'EEEE, d MMMM y' : 'EEEE, d MMMM').format(date);
}

String compactDateLabel(DateTime date) => DateFormat('d MMM y').format(date);

/// The heading shown in the calendar toolbar for the active view.
String periodTitleFor(
  CalendarViewMode view,
  DateTime anchor,
  int weekStartsOn,
) {
  switch (view) {
    case CalendarViewMode.month:
      return monthYearLabel(anchor);
    case CalendarViewMode.day:
      final includeYear = anchor.year != DateTime.now().year;
      return fullDateLabel(anchor, includeYear: includeYear);
    case CalendarViewMode.agenda:
      return 'Upcoming';
    case CalendarViewMode.week:
      final start = startOfWeek(anchor, weekStartsOn);
      final end = addDays(start, 6);
      if (start.year != end.year) {
        return '${DateFormat('MMM d, y').format(start)} – ${DateFormat('MMM d, y').format(end)}';
      }
      if (start.month != end.month) {
        return '${DateFormat('MMM d').format(start)} – ${DateFormat('MMM d, y').format(end)}';
      }
      return '${DateFormat('MMM d').format(start)} – ${DateFormat('d, y').format(end)}';
  }
}
