import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_connection.dart';
import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'event_actions.dart';

/// Rich event card used in the day rail, mobile lists and agenda.
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.occurrence,
    required this.onTap,
    this.compact = false,
    this.showDate = false,
    this.highlight = false,
  });

  final EventOccurrence occurrence;
  final VoidCallback onTap;
  final bool compact;
  final bool showDate;

  /// Adds a stronger border and shadow for cards sitting directly on canvas.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CalendarController>();
    final colors = context.colors;
    final event = occurrence.event;
    final category = controller.categoryById(event.categoryId);
    final connection = controller.connectionForEvent(event);
    final accent = controller.colorForEvent(event);
    final fg = context.categoryForeground(accent);
    final tint = context.categoryTint(accent);
    final radius = BorderRadius.circular(16);

    final timeLabel = formatEventTime(
      occurrence,
      use24Hour: controller.use24Hour,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: highlight
            ? [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: context.isDark ? 0.22 : 0.05,
                  ),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: tint,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: () {
            final box = context.findRenderObject() as RenderBox?;
            final overlay =
                Overlay.of(context).context.findRenderObject() as RenderBox?;
            final position = box != null && overlay != null
                ? box.localToGlobal(
                    Offset(box.size.width - 14, box.size.height - 14),
                    ancestor: overlay,
                  )
                : null;
            showEventActionMenu(
              context,
              event,
              onEdit: onTap,
              position: position,
              alignRight: position != null,
            );
          },
          onSecondaryTapDown: (details) => showEventActionMenu(
            context,
            event,
            onEdit: onTap,
            position: details.globalPosition,
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: accent.withValues(alpha: context.isDark ? 0.42 : 0.28),
              ),
            ),
            padding: EdgeInsets.all(compact ? 12 : 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: compact ? 36 : 40,
                  height: compact ? 36 : 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(
                      alpha: context.isDark ? 0.30 : 0.19,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    controller.iconForEvent(event),
                    size: compact ? 18 : 20,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              event.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: compact ? 13.5 : 14.5,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                                letterSpacing: -0.1,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          if (event.isRecurring)
                            Padding(
                              padding: const EdgeInsets.only(left: 6, top: 2),
                              child: Tooltip(
                                message: event.recurrence.label,
                                child: Icon(
                                  Icons.repeat_rounded,
                                  size: 14,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                          const SizedBox(width: 2),
                          Transform.translate(
                            offset: Offset(compact ? 5 : 6, compact ? -3 : -4),
                            child: EventActionsButton(
                              event: event,
                              onEdit: onTap,
                              size: compact ? 26 : 28,
                              iconSize: compact ? 17 : 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            timeLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                          _Dot(
                            color: colors.textTertiary.withValues(alpha: 0.65),
                          ),
                          Text(
                            category.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                          if (showDate) ...[
                            _Dot(
                              color: colors.textTertiary.withValues(
                                alpha: 0.65,
                              ),
                            ),
                            Text(
                              mediumDateLabel(occurrence.start),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (connection != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              connection.provider.icon,
                              size: 12.5,
                              color: context.categoryForeground(
                                connection.color,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                connection.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (event.location.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.place_outlined,
                                size: 13.5,
                                color: colors.textTertiary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                event.location,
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
                      ],
                      if (!compact && event.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(
                          event.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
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

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: 3,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
