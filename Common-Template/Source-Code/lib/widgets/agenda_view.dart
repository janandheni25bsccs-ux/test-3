import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'empty_state.dart';
import 'event_card.dart';

/// Chronological list of upcoming events, grouped by day.
class AgendaView extends StatelessWidget {
  const AgendaView({
    super.key,
    required this.expanded,
    required this.onEditEvent,
    required this.onAddEvent,
    this.bottomInset = 0,
  });

  /// When true, fills the available height and scrolls internally (desktop).
  final bool expanded;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onAddEvent;

  /// Extra scroll padding at the end of the list (e.g. to clear a FAB).
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final occurrences = controller.agendaOccurrences();
    final groups = <DateTime, List<EventOccurrence>>{};
    for (final occurrence in occurrences) {
      final day = dateOnly(occurrence.start);
      groups.putIfAbsent(day, () => <EventOccurrence>[]).add(occurrence);
    }

    final radius = BorderRadius.circular(22);
    final panelDecoration = BoxDecoration(
      color: colors.surface,
      borderRadius: radius,
      border: Border.all(color: colors.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: context.isDark ? 0.22 : 0.04),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    );

    if (groups.isEmpty) {
      final empty = EmptyState(
        icon: Icons.event_available_rounded,
        title: 'Your schedule is clear',
        message:
            'Nothing coming up in the next 120 days.\nA blank page is an invitation — plan something worth looking forward to.',
        actionLabel: 'Plan an event',
        onAction: () => onAddEvent(controller.today),
      );
      if (!expanded) {
        return Container(
          decoration: panelDecoration,
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: empty,
        );
      }
      return Container(
        decoration: panelDecoration,
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: empty,
        ),
      );
    }

    final listChildren = <Widget>[
      Padding(
        padding: EdgeInsets.fromLTRB(expanded ? 24 : 16, 18, expanded ? 24 : 16, 4),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Next 120 days',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                  color: colors.textPrimary,
                ),
              ),
            ),
            Text(
              '${occurrences.length} event${occurrences.length == 1 ? '' : 's'}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      for (final entry in groups.entries)
        _AgendaDayGroup(
          day: entry.key,
          events: entry.value,
          today: controller.today,
          compact: !expanded,
          onEditEvent: onEditEvent,
        ),
      SizedBox(height: expanded ? 18 + bottomInset : 8),
    ];

    if (!expanded) {
      return Container(
        decoration: panelDecoration,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: listChildren,
        ),
      );
    }

    return Container(
      decoration: panelDecoration,
      clipBehavior: Clip.antiAlias,
      child: ListView(
        padding: EdgeInsets.zero,
        children: listChildren,
      ),
    );
  }
}

class _AgendaDayGroup extends StatelessWidget {
  const _AgendaDayGroup({
    required this.day,
    required this.events,
    required this.today,
    required this.compact,
    required this.onEditEvent,
  });

  final DateTime day;
  final List<EventOccurrence> events;
  final DateTime today;
  final bool compact;
  final ValueChanged<CalendarEvent> onEditEvent;

  String _relativeLabel() {
    if (isSameDay(day, today)) return 'Today';
    if (isSameDay(day, addDays(today, 1))) return 'Tomorrow';
    if (isSameDay(day, addDays(today, -1))) return 'Yesterday';
    return DateFormat('EEEE').format(day);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isToday = isSameDay(day, today);
    final horizontal = compact ? 14.0 : 24.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, compact ? 12 : 14, horizontal, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: compact ? 42 : 50,
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      fontFamily: 'InstrumentSerif',
                      fontSize: compact ? 31 : 36,
                      height: 0.95,
                      fontWeight: FontWeight.w400,
                      color: isToday ? colors.primary : colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    DateFormat('MMM').format(day).toUpperCase(),
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: isToday ? colors.primary : colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: compact ? 10 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 1),
                  child: Row(
                    children: [
                      Text(
                        _relativeLabel(),
                        style: TextStyle(
                          fontSize: compact ? 12.5 : 13.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.1,
                          color: colors.textPrimary,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Container(
                          width: 3,
                          height: 3,
                          decoration: BoxDecoration(
                            color: colors.textTertiary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          DateFormat('d MMMM y').format(day),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                for (final occurrence in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: EventCard(
                      occurrence: occurrence,
                      compact: compact,
                      highlight: true,
                      onTap: () => onEditEvent(occurrence.event),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
