import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'empty_state.dart';
import 'event_card.dart';

/// Phone-friendly week view: a compact 7-day strip plus the chosen day's list.
class MobileWeekView extends StatelessWidget {
  const MobileWeekView({
    super.key,
    required this.onEditEvent,
    required this.onAddEvent,
  });

  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onAddEvent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final days = weekDays(controller.anchorDate, controller.weekStartsOn);
    final weekOccurrences = controller.occurrencesForRange(
      days.first,
      addDays(days.last, 1),
    );

    final dotsByDay = <String, List<Color>>{};
    for (final day in days) {
      final dayStart = dateOnly(day);
      final dayEnd = addDays(dayStart, 1);
      final colorsForDay = <Color>[];
      for (final occurrence in weekOccurrences) {
        if (occurrence.start.isBefore(dayEnd) &&
            occurrence.end.isAfter(dayStart)) {
          colorsForDay.add(controller.colorForEvent(occurrence.event));
        }
      }
      dotsByDay[dateKey(day)] = colorsForDay;
    }

    final radius = BorderRadius.circular(20);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
          child: Container(
            height: 74,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: radius,
              border: Border.all(color: colors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: context.isDark ? 0.22 : 0.04,
                  ),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                for (final day in days)
                  Expanded(
                    child: _MobileWeekDay(
                      day: day,
                      isToday: isSameDay(day, controller.today),
                      isSelected: isSameDay(day, controller.selectedDate),
                      dots: dotsByDay[dateKey(day)] ?? const [],
                      onTap: () => controller.selectDate(day),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: DayAgendaList(
            day: controller.selectedDate,
            onEditEvent: onEditEvent,
            onAddEvent: onAddEvent,
            showDateHeader: true,
          ),
        ),
      ],
    );
  }
}

class _MobileWeekDay extends StatelessWidget {
  const _MobileWeekDay({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.dots,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final List<Color> dots;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(14);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: colors.primary.withValues(alpha: 0.05),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              DateFormat('EEEEE').format(day).toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                color: isSelected || isToday
                    ? colors.primary
                    : colors.textTertiary,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? colors.primary : Colors.transparent,
                shape: BoxShape.circle,
                border: isToday && !isSelected
                    ? Border.all(color: colors.primary, width: 1.4)
                    : null,
              ),
              child: Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: isSelected
                      ? Colors.white
                      : (isToday ? colors.primary : colors.textPrimary),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 5,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final color in dots.take(3)) ...[
                    Container(
                      width: 4.5,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? context.categoryForeground(color)
                            : context
                                  .categoryForeground(color)
                                  .withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 2),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Scrollable list of one day's events, used by phone day/week views.
class DayAgendaList extends StatelessWidget {
  const DayAgendaList({
    super.key,
    required this.day,
    required this.onEditEvent,
    required this.onAddEvent,
    this.showDateHeader = true,
  });

  final DateTime day;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onAddEvent;
  final bool showDateHeader;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final occurrences = controller.occurrencesForDay(day);
    final normalizedDay = dateOnly(day);
    final isToday = isSameDay(normalizedDay, controller.today);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 118),
      physics: const ClampingScrollPhysics(),
      children: [
        if (showDateHeader)
          Padding(
            padding: const EdgeInsets.only(bottom: 12, top: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${normalizedDay.day}',
                  style: TextStyle(
                    fontFamily: 'InstrumentSerif',
                    fontSize: 40,
                    height: 0.88,
                    fontWeight: FontWeight.w400,
                    color: isToday ? colors.primary : colors.textPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isToday
                            ? 'TODAY · ${DateFormat('EEEE').format(normalizedDay).toUpperCase()}'
                            : DateFormat('EEEE')
                                  .format(normalizedDay)
                                  .toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          color: isToday
                              ? colors.primary
                              : colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        DateFormat('MMMM yyyy').format(normalizedDay),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    occurrences.isEmpty
                        ? 'Free day'
                        : '${occurrences.length} event${occurrences.length == 1 ? '' : 's'}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (occurrences.isEmpty)
          Container(
            constraints: const BoxConstraints(minHeight: 300),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: colors.border),
            ),
            child: EmptyState(
              icon: Icons.wb_sunny_outlined,
              title: 'A wide open day',
              message: 'Nothing scheduled yet. Add an event\nor simply enjoy the breathing room.',
              actionLabel: 'Add event',
              onAction: () => onAddEvent(normalizedDay),
            ),
          )
        else
          for (final occurrence in occurrences)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: EventCard(
                occurrence: occurrence,
                highlight: true,
                onTap: () => onEditEvent(occurrence.event),
              ),
            ),
      ],
    );
  }
}
