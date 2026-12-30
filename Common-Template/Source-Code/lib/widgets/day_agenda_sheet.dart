import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'empty_state.dart';
import 'event_card.dart';
import 'event_editor_dialog.dart';

/// Shows every event for [day] in a sheet. Used by compact month cells when
/// the side rail is not visible.
Future<void> showDayAgendaSheet(BuildContext context, DateTime day) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    elevation: 0,
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      return Padding(
        padding: EdgeInsets.fromLTRB(10, 24, 10, math.max(10, media.padding.bottom)),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: media.size.height * 0.82,
            ),
            child: _DayAgendaSheet(day: dateOnly(day)),
          ),
        ),
      );
    },
  );
}

class _DayAgendaSheet extends StatelessWidget {
  const _DayAgendaSheet({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final occurrences = controller.occurrencesForDay(day);
    final isToday = isSameDay(day, controller.today);
    final radius = BorderRadius.circular(26);

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${day.day}',
                  style: TextStyle(
                    fontFamily: 'InstrumentSerif',
                    fontSize: 50,
                    height: 0.86,
                    fontWeight: FontWeight.w400,
                    color: isToday ? colors.primary : colors.textPrimary,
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
                          DateFormat('EEEE').format(day).toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.3,
                            color: isToday ? colors.primary : colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('d MMMM y').format(day),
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
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
            child: Text(
              occurrences.isEmpty
                  ? 'Nothing planned for this day.'
                  : '${occurrences.length} event${occurrences.length == 1 ? '' : 's'} · ${_summary(occurrences)}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
          Divider(height: 1, color: colors.border),
          Flexible(
            child: occurrences.isEmpty
                ? const SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.spa_outlined,
                      title: 'A clear day',
                      message: 'Nothing scheduled yet — there is room\nfor something spontaneous.',
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    itemCount: occurrences.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final occurrence = occurrences[index];
                      return EventCard(
                        occurrence: occurrence,
                        highlight: true,
                        onTap: () => showEventEditor(
                          context,
                          event: occurrence.event,
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: FilledButton.icon(
              onPressed: () => showEventEditor(context, initialDate: day),
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('Add event on this day'),
            ),
          ),
        ],
      ),
    );
  }

  String _summary(List<EventOccurrence> occurrences) {
    final timed = occurrences.where((item) => !item.event.allDay);
    final planned = timed.fold<Duration>(
      Duration.zero,
      (total, item) => total + item.duration,
    );
    if (planned.inMinutes == 0) return 'all day';
    return '${formatDurationCompact(planned)} planned';
  }
}
