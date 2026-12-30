import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'empty_state.dart';
import 'event_card.dart';
import 'month_view.dart';

/// Phone-friendly month view: the compact grid with dots followed by the
/// selected day's agenda so a tap always has an immediate, readable result.
class MobileMonthView extends StatelessWidget {
  const MobileMonthView({
    super.key,
    required this.onShowDay,
    required this.onAddEvent,
    required this.onEditEvent,
  });

  final ValueChanged<DateTime> onShowDay;
  final ValueChanged<DateTime> onAddEvent;
  final ValueChanged<CalendarEvent> onEditEvent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final selected = dateOnly(controller.selectedDate);
    final occurrences = controller.selectedDateOccurrences;
    final isToday = isSameDay(selected, controller.today);
    final weekday = DateFormat('EEEE').format(selected).toUpperCase();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 116),
      physics: const ClampingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MonthView(
            expanded: false,
            compact: true,
            onShowDay: onShowDay,
            onAddEvent: onAddEvent,
            onEditEvent: onEditEvent,
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isToday ? 'TODAY · $weekday' : weekday,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: isToday ? colors.primary : colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          DateFormat('d MMMM').format(selected),
                          style: TextStyle(
                            fontFamily: 'InstrumentSerif',
                            fontSize: 28,
                            height: 1.05,
                            fontWeight: FontWeight.w400,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          occurrences.isEmpty
                              ? 'Free day'
                              : '${occurrences.length} event${occurrences.length == 1 ? '' : 's'}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              TextButton.icon(
                onPressed: () => onAddEvent(selected),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add'),
                style: TextButton.styleFrom(
                  backgroundColor: colors.primarySoft,
                  foregroundColor: colors.primary,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (occurrences.isEmpty)
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.border),
              ),
              child: EmptyState(
                icon: Icons.spa_outlined,
                title: 'A clear day',
                message: 'Nothing planned for this day.\nThere is room for something spontaneous.',
                compact: true,
                actionLabel: 'Add event',
                onAction: () => onAddEvent(selected),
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
      ),
    );
  }
}
