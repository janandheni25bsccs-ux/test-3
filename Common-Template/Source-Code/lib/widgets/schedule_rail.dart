import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'empty_state.dart';
import 'event_actions.dart';
import 'event_card.dart';

/// Right-hand rail with a crafted view of the selected day and what's next.
class ScheduleRail extends StatelessWidget {
  const ScheduleRail({
    super.key,
    required this.onEditEvent,
    required this.onAddEvent,
  });

  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onAddEvent;

  String _summary(List<EventOccurrence> occurrences) {
    if (occurrences.isEmpty) return 'A clear day. Room to breathe.';
    final timed = occurrences.where((item) => !item.event.allDay);
    final planned = timed.fold<Duration>(
      Duration.zero,
      (total, item) => total + item.duration,
    );
    final count = occurrences.length;
    final parts = <String>['$count event${count == 1 ? '' : 's'}'];
    if (planned.inMinutes > 0) {
      parts.add('${formatDurationCompact(planned)} planned');
    } else {
      parts.add('all day');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final selected = dateOnly(controller.selectedDate);
    final occurrences = controller.selectedDateOccurrences;
    final upcoming = controller.upcomingAfter(selected, limit: 3);
    final isToday = isSameDay(selected, controller.today);
    final isTomorrow = isSameDay(selected, addDays(controller.today, 1));

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'DAY DETAILS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: colors.textTertiary,
                  ),
                ),
                const Spacer(),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'On this device',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${selected.day}',
                  style: TextStyle(
                    fontFamily: 'InstrumentSerif',
                    fontSize: 58,
                    height: 0.86,
                    fontWeight: FontWeight.w400,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          DateFormat('EEEE').format(selected).toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.3,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('MMMM yyyy').format(selected),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isToday || isTomorrow)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isToday
                            ? colors.primarySoft
                            : colors.surfaceMuted,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isToday
                              ? colors.primary.withValues(alpha: 0.16)
                              : colors.border,
                        ),
                      ),
                      child: Text(
                        isToday ? 'TODAY' : 'TOMORROW',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: isToday
                              ? colors.primary
                              : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _summary(occurrences),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 8),
                children: [
                  if (occurrences.isEmpty)
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceMuted.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: colors.border),
                      ),
                      child: const EmptyState(
                        icon: Icons.spa_outlined,
                        title: 'Nothing planned yet',
                        message: 'A little whitespace is good\nfor the soul.',
                        compact: true,
                      ),
                    )
                  else
                    for (final occurrence in occurrences)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: EventCard(
                          occurrence: occurrence,
                          compact: true,
                          onTap: () => onEditEvent(occurrence.event),
                        ),
                      ),
                  if (upcoming.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10, left: 2),
                      child: Row(
                        children: [
                          Text(
                            'COMING UP',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                              color: colors.textTertiary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(height: 1, color: colors.border),
                          ),
                        ],
                      ),
                    ),
                    for (final occurrence in upcoming)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: _UpcomingTile(
                          occurrence: occurrence,
                          onTap: () => onEditEvent(occurrence.event),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            _AddEventButton(onTap: () => onAddEvent(selected)),
          ],
        ),
      ),
    );
  }
}

class _UpcomingTile extends StatelessWidget {
  const _UpcomingTile({required this.occurrence, required this.onTap});

  final EventOccurrence occurrence;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final accent = controller.colorForEvent(occurrence.event);
    final fg = context.categoryForeground(accent);
    final radius = BorderRadius.circular(12);
    return EventContextMenuRegion(
      event: occurrence.event,
      onEdit: onTap,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.surfaceHover.withValues(alpha: 0.7),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(
                      alpha: context.isDark ? 0.22 : 0.13,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    controller.iconForEvent(occurrence.event),
                    size: 17,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        occurrence.event.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${mediumDateLabel(occurrence.start)} · ${formatEventTime(occurrence, use24Hour: controller.use24Hour)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddEventButton extends StatelessWidget {
  const _AddEventButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(14);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: colors.primary.withValues(alpha: 0.045),
        child: SizedBox(
          height: 46,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.add_rounded, size: 16, color: colors.primary),
              ),
              const SizedBox(width: 8),
              Text(
                'Add event',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
