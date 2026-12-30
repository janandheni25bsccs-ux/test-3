import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_connection.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import 'calendar_connections.dart';

/// A single strip above the active view that gathers every connected calendar.
///
/// Coloured chips double as a legend and a quick visibility filter, so events
/// from different accounts can be read together or toggled without leaving the
/// calendar view.
class UnifiedCalendarBar extends StatelessWidget {
  const UnifiedCalendarBar({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CalendarController>();
    final connections = controller.connections;
    if (connections.isEmpty) return const SizedBox.shrink();

    final enabledCount = connections
        .where((connection) => connection.enabled)
        .length;
    final allVisible = enabledCount == connections.length;
    final eventCount = connections
        .where((connection) => connection.enabled)
        .fold<int>(
          0,
          (total, connection) =>
              total + controller.eventCountForConnection(connection.id),
        );
    final totalEvents = connections.fold<int>(
      0,
      (total, connection) =>
          total + controller.eventCountForConnection(connection.id),
    );

    final String summary;
    if (enabledCount == 0) {
      summary = 'All connected calendars hidden';
    } else if (allVisible) {
      final label = connections.length == 1 ? 'calendar' : 'calendars';
      summary =
          '${connections.length} $label · $eventCount event${eventCount == 1 ? '' : 's'} together';
    } else {
      summary =
          '$enabledCount of ${connections.length} calendars · $eventCount event${eventCount == 1 ? '' : 's'} shown';
    }

    final colors = context.colors;
    final compact = MediaQuery.sizeOf(context).width < 640;

    return Container(
      key: const Key('unified-calendar-bar'),
      padding: EdgeInsets.fromLTRB(12, compact ? 9 : 10, 12, compact ? 9 : 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDark ? 0.18 : 0.035,
            ),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          final header = Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.layers_rounded,
                  size: 18,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 9),
              if (wide)
                SizedBox(
                  width: 220,
                  child: _UnifiedHeaderText(summary: summary),
                )
              else
                Expanded(child: _UnifiedHeaderText(summary: summary)),
            ],
          );

          final chips = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _AllCalendarsChip(
                  key: const Key('unified-calendar-all'),
                  selected: allVisible,
                  count: totalEvents,
                  onTap: allVisible ? null : controller.showAllConnections,
                ),
                for (final connection in connections) ...[
                  const SizedBox(width: 7),
                  _ConnectionChip(
                    key: Key('unified-calendar-chip-${connection.id}'),
                    connection: connection,
                    count: controller.eventCountForConnection(connection.id),
                    onTap: () => controller.toggleConnection(connection.id),
                  ),
                ],
              ],
            ),
          );

          if (wide) {
            return Row(
              children: [
                header,
                const SizedBox(width: 12),
                Container(width: 1, height: 30, color: colors.border),
                const SizedBox(width: 12),
                Expanded(child: chips),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [header, const SizedBox(height: 8), chips],
          );
        },
      ),
    );
  }
}

class _UnifiedHeaderText extends StatelessWidget {
  const _UnifiedHeaderText({required this.summary});

  final String summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'All calendars',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.15,
            height: 1.2,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.2,
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _AllCalendarsChip extends StatelessWidget {
  const _AllCalendarsChip({
    super.key,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final bool selected;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(20);
    return Tooltip(
      message: selected
          ? 'All connected calendars shown'
          : 'Show all connected calendars',
      child: Material(
        color: selected
            ? colors.primarySoft.withValues(alpha: context.isDark ? 0.82 : 0.92)
            : colors.surfaceMuted.withValues(alpha: 0.65),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected
                ? colors.primary.withValues(alpha: 0.42)
                : colors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 11, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.layers_rounded,
                  size: 15,
                  color: selected ? colors.primary : colors.textSecondary,
                ),
                const SizedBox(width: 5),
                Text(
                  'All calendars',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? colors.primary : colors.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                _CountPill(
                  label: '$count',
                  foreground: selected ? colors.primary : colors.textSecondary,
                  background: (selected ? colors.primary : colors.textSecondary)
                      .withValues(alpha: 0.12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectionChip extends StatelessWidget {
  const _ConnectionChip({
    super.key,
    required this.connection,
    required this.count,
    required this.onTap,
  });

  final CalendarConnection connection;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = connection.color;
    final selected = connection.enabled;
    final radius = BorderRadius.circular(20);
    return Tooltip(
      message: selected ? 'Hide ${connection.name}' : 'Show ${connection.name}',
      child: Material(
        color: selected
            ? Color.alphaBlend(
                color.withValues(alpha: context.isDark ? 0.22 : 0.10),
                colors.surface,
              )
            : colors.surfaceMuted.withValues(alpha: 0.65),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected
                ? color.withValues(alpha: context.isDark ? 0.62 : 0.46)
                : colors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 5, 9, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: selected ? 1 : 0.55,
                  child: ConnectionBadge(
                    provider: connection.provider,
                    colorValue: connection.colorValue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 142),
                  child: Text(
                    connection.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.05,
                      color: selected
                          ? colors.textPrimary
                          : colors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _CountPill(
                  label: '$count',
                  foreground: selected
                      ? context.categoryForeground(color)
                      : colors.textTertiary,
                  background: (selected ? color : colors.textTertiary)
                      .withValues(alpha: context.isDark ? 0.22 : 0.11),
                ),
                if (!selected) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.visibility_off_outlined,
                    size: 12.5,
                    color: colors.textTertiary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          height: 1.15,
          color: foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
