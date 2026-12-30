import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'event_actions.dart';

/// Month grid with a responsive dot layout on phones and event pills on
/// tablet/desktop. The panel itself is clipped and rounded.
class MonthView extends StatelessWidget {
  const MonthView({
    super.key,
    required this.expanded,
    required this.compact,
    required this.onShowDay,
    required this.onAddEvent,
    required this.onEditEvent,
  });

  /// When true the grid fills the available height (tablet/desktop).
  final bool expanded;

  /// When true cells use dots instead of event titles (phones).
  final bool compact;

  final ValueChanged<DateTime> onShowDay;
  final ValueChanged<DateTime> onAddEvent;
  final ValueChanged<CalendarEvent> onEditEvent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final days = monthGridDays(controller.anchorDate, controller.weekStartsOn);
    final occurrences = controller.occurrencesForRange(
      days.first,
      addDays(days.last, 1),
    );

    final byDay = <String, List<EventOccurrence>>{};
    for (final day in days) {
      final dayStart = dateOnly(day);
      final dayEnd = addDays(dayStart, 1);
      byDay[dateKey(day)] = occurrences
          .where(
            (occurrence) =>
                occurrence.start.isBefore(dayEnd) &&
                occurrence.end.isAfter(dayStart),
          )
          .toList();
    }

    final radius = BorderRadius.circular(22);
    return Container(
      decoration: BoxDecoration(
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
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Container(
            height: 38,
            decoration: BoxDecoration(
              color: colors.surfaceMuted.withValues(alpha: 0.55),
              border: Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Row(
              children: [
                for (final day in days.take(7))
                  Expanded(
                    child: Center(
                      child: Text(
                        DateFormat('EEE').format(day).toUpperCase(),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (expanded)
            Expanded(child: _buildGrid(context, controller, days, byDay, true))
          else
            _buildGrid(context, controller, days, byDay, false),
        ],
      ),
    );
  }

  Widget _buildGrid(
    BuildContext context,
    CalendarController controller,
    List<DateTime> days,
    Map<String, List<EventOccurrence>> byDay,
    bool expanded,
  ) {
    if (!expanded) {
      final rowHeight = compact ? 64.0 : 76.0;
      return SizedBox(
        height: rowHeight * 6,
        child: Column(
          children: [
            for (var row = 0; row < 6; row++)
              SizedBox(
                height: rowHeight,
                child: Row(
                  children: [
                    for (var column = 0; column < 7; column++)
                      Expanded(
                        child: _buildCell(
                          context,
                          controller,
                          days[row * 7 + column],
                          byDay[dateKey(days[row * 7 + column])] ?? const [],
                          row,
                          column,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var row = 0; row < 6; row++)
          Expanded(
            child: Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: _buildCell(
                      context,
                      controller,
                      days[row * 7 + column],
                      byDay[dateKey(days[row * 7 + column])] ?? const [],
                      row,
                      column,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCell(
    BuildContext context,
    CalendarController controller,
    DateTime day,
    List<EventOccurrence> events,
    int row,
    int column,
  ) {
    return _MonthDayCell(
      key: ValueKey(dateKey(day)),
      day: day,
      events: events,
      controller: controller,
      compact: compact,
      isLastColumn: column == 6,
      isLastRow: row == 5,
      onSelect: () => controller.selectDate(day),
      onShowDay: () => onShowDay(day),
      onAdd: () => onAddEvent(day),
      onEdit: onEditEvent,
    );
  }
}

class _MonthDayCell extends StatefulWidget {
  const _MonthDayCell({
    super.key,
    required this.day,
    required this.events,
    required this.controller,
    required this.compact,
    required this.isLastColumn,
    required this.isLastRow,
    required this.onSelect,
    required this.onShowDay,
    required this.onAdd,
    required this.onEdit,
  });

  final DateTime day;
  final List<EventOccurrence> events;
  final CalendarController controller;
  final bool compact;
  final bool isLastColumn;
  final bool isLastRow;
  final VoidCallback onSelect;
  final VoidCallback onShowDay;
  final VoidCallback onAdd;
  final ValueChanged<CalendarEvent> onEdit;

  @override
  State<_MonthDayCell> createState() => _MonthDayCellState();
}

class _MonthDayCellState extends State<_MonthDayCell> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = widget.controller;
    final day = widget.day;
    final inMonth = isSameMonth(day, controller.anchorDate);
    final isToday = isSameDay(day, controller.today);
    final isSelected = isSameDay(day, controller.selectedDate);

    Color background;
    if (!inMonth) {
      background = colors.surfaceMuted.withValues(
        alpha: context.isDark ? 0.55 : 0.72,
      );
    } else if (isSelected) {
      background = Color.alphaBlend(
        colors.primary.withValues(alpha: context.isDark ? 0.11 : 0.045),
        colors.surface,
      );
    } else {
      background = colors.surface;
    }

    return MouseRegion(
      onEnter: (_) {
        if (!_hovering) setState(() => _hovering = true);
      },
      onExit: (_) {
        if (_hovering) setState(() => _hovering = false);
      },
      child: Container(
        decoration: BoxDecoration(
          color: background,
          border: Border(
            right: widget.isLastColumn
                ? BorderSide.none
                : BorderSide(color: colors.border.withValues(alpha: 0.85)),
            bottom: widget.isLastRow
                ? BorderSide.none
                : BorderSide(color: colors.border.withValues(alpha: 0.85)),
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onSelect,
                  hoverColor: Colors.transparent,
                  splashColor: colors.primary.withValues(alpha: 0.05),
                  highlightColor: Colors.transparent,
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    widget.compact ? 4 : 7,
                    widget.compact ? 6 : 7,
                    widget.compact ? 4 : 6,
                    0,
                  ),
                  child: SizedBox(
                    height: 27,
                    child: Row(
                      children: [
                        _DayBadge(
                          day: day,
                          isToday: isToday,
                          isSelected: isSelected,
                          inMonth: inMonth,
                          compact: widget.compact,
                          onTap: widget.onSelect,
                        ),
                        const Spacer(),
                        if (!widget.compact && _hovering)
                          _CellAddButton(
                            label: 'Add event on ${mediumDateLabel(day)}',
                            onTap: widget.onAdd,
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: widget.compact
                      ? _CompactDots(
                          events: widget.events,
                          controller: controller,
                          inMonth: inMonth,
                          isSelected: isSelected,
                        )
                      : _EventPills(
                          events: widget.events,
                          controller: controller,
                          onEdit: widget.onEdit,
                          onShowDay: widget.onShowDay,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayBadge extends StatelessWidget {
  const _DayBadge({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.inMonth,
    required this.compact,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final bool inMonth;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final size = compact ? 25.0 : 27.0;

    Color background = Colors.transparent;
    Color foreground;
    BorderSide borderSide = BorderSide.none;

    if (isToday) {
      background = colors.primary;
      foreground = Colors.white;
    } else if (isSelected) {
      background = colors.primarySoft;
      foreground = colors.primary;
      borderSide = BorderSide(color: colors.primary.withValues(alpha: 0.55));
    } else if (inMonth) {
      foreground = colors.textPrimary;
    } else {
      foreground = colors.textTertiary;
    }

    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: background,
        shape: CircleBorder(side: borderSide),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.10),
          child: Center(
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: isToday || isSelected || inMonth
                    ? FontWeight.w700
                    : FontWeight.w600,
                height: 1,
                color: foreground,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CellAddButton extends StatelessWidget {
  const _CellAddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: label,
      child: Material(
        color: colors.primarySoft,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 22,
            height: 22,
            child: Icon(Icons.add_rounded, size: 15, color: colors.primary),
          ),
        ),
      ),
    );
  }
}

class _EventPills extends StatelessWidget {
  const _EventPills({
    required this.events,
    required this.controller,
    required this.onEdit,
    required this.onShowDay,
  });

  final List<EventOccurrence> events;
  final CalendarController controller;
  final ValueChanged<CalendarEvent> onEdit;
  final VoidCallback onShowDay;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        const itemHeight = 20.0;
        const gap = 3.0;
        const top = 3.0;
        final available = constraints.maxHeight - top - 2;
        if (available < itemHeight) return const SizedBox.shrink();

        final capacity = ((available + gap) / (itemHeight + gap)).floor();
        final total = events.length;
        var visibleCount = total;
        var showMore = false;
        if (total > capacity) {
          if (capacity >= 2) {
            visibleCount = capacity - 1;
            showMore = true;
          } else {
            visibleCount = capacity;
            showMore = false;
          }
        }
        visibleCount = visibleCount.clamp(0, total);

        return Padding(
          padding: const EdgeInsets.fromLTRB(5, top, 5, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < visibleCount; i++) ...[
                if (i > 0) const SizedBox(height: gap),
                _EventPill(
                  occurrence: events[i],
                  accent: controller.colorForEvent(events[i].event),
                  sourceIcon:
                      controller.connectionForEvent(events[i].event) == null
                      ? null
                      : controller.iconForEvent(events[i].event),
                  sourceName: controller
                      .connectionForEvent(events[i].event)
                      ?.name,
                  use24Hour: controller.use24Hour,
                  onTap: () => onEdit(events[i].event),
                ),
              ],
              if (showMore)
                SizedBox(
                  height: itemHeight,
                  child: Padding(
                    padding: EdgeInsets.only(top: visibleCount > 0 ? 2 : 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _MoreButton(
                        label: '+${total - visibleCount} more',
                        onTap: onShowDay,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _EventPill extends StatelessWidget {
  const _EventPill({
    required this.occurrence,
    required this.accent,
    required this.sourceIcon,
    required this.sourceName,
    required this.use24Hour,
    required this.onTap,
  });

  final EventOccurrence occurrence;
  final Color accent;
  final IconData? sourceIcon;
  final String? sourceName;
  final bool use24Hour;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = context.categoryForeground(accent);
    final event = occurrence.event;
    final timeLabel = formatEventTime(occurrence, use24Hour: use24Hour);
    final sourceSuffix = sourceName == null ? '' : ' · $sourceName';
    return EventContextMenuRegion(
      event: event,
      onEdit: onTap,
      child: Tooltip(
        message: '${event.title} · $timeLabel$sourceSuffix',
        waitDuration: const Duration(milliseconds: 650),
        child: Material(
          color: Color.alphaBlend(
            accent.withValues(alpha: context.isDark ? 0.25 : 0.14),
            colors.surface,
          ),
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 20,
              child: Row(
                children: [
                  Container(
                    width: 3.5,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(width: sourceIcon == null ? 5 : 4),
                  if (sourceIcon != null) ...[
                    Icon(sourceIcon, size: 11, color: fg),
                    const SizedBox(width: 3),
                  ],
                  Expanded(
                    child: Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.05,
                        color: colors.textPrimary,
                        height: 1.1,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Edit event',
                    child: IconButton(
                      onPressed: onTap,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 20,
                        minHeight: 20,
                        maxWidth: 20,
                        maxHeight: 20,
                      ),
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 12,
                        color: fg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: colors.primary.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactDots extends StatelessWidget {
  const _CompactDots({
    required this.events,
    required this.controller,
    required this.inMonth,
    required this.isSelected,
  });

  final List<EventOccurrence> events;
  final CalendarController controller;
  final bool inMonth;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final total = events.length;
    final showOverflowCount = total > 4;
    final visibleCount = showOverflowCount ? 3 : total;

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 5, left: 2, right: 2),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 3,
          runSpacing: 3,
          children: [
            for (var i = 0; i < visibleCount; i++)
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: context
                      .categoryForeground(
                        controller.colorForEvent(events[i].event),
                      )
                      .withValues(alpha: inMonth || isSelected ? 0.95 : 0.45),
                  shape: BoxShape.circle,
                ),
              ),
            if (showOverflowCount)
              Text(
                '+${total - visibleCount}',
                style: TextStyle(
                  fontSize: 8.5,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: inMonth ? colors.textSecondary : colors.textTertiary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
