import 'dart:async';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'event_actions.dart';

const double _hourHeight = 64;
const double _gutterWidth = 62;

/// Desktop/tablet week timeline: day headers, all-day strip and hour grid.
class WeekTimelineView extends StatelessWidget {
  const WeekTimelineView({
    super.key,
    required this.onEditEvent,
    required this.onCreateAt,
    required this.onShowDay,
  });

  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onCreateAt;
  final ValueChanged<DateTime> onShowDay;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CalendarController>();
    return TimelineCalendar(
      days: weekDays(controller.anchorDate, controller.weekStartsOn),
      showHeader: true,
      onEditEvent: onEditEvent,
      onCreateAt: onCreateAt,
      onShowDay: onShowDay,
    );
  }
}

/// Desktop/tablet single-day timeline.
class DayTimelineView extends StatelessWidget {
  const DayTimelineView({
    super.key,
    required this.onEditEvent,
    required this.onCreateAt,
    required this.onShowDay,
  });

  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onCreateAt;
  final ValueChanged<DateTime> onShowDay;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CalendarController>();
    return TimelineCalendar(
      days: [dateOnly(controller.anchorDate)],
      showHeader: false,
      onEditEvent: onEditEvent,
      onCreateAt: onCreateAt,
      onShowDay: onShowDay,
    );
  }
}

class TimelineCalendar extends StatefulWidget {
  const TimelineCalendar({
    super.key,
    required this.days,
    required this.showHeader,
    required this.onEditEvent,
    required this.onCreateAt,
    required this.onShowDay,
  });

  final List<DateTime> days;
  final bool showHeader;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onCreateAt;
  final ValueChanged<DateTime> onShowDay;

  @override
  State<TimelineCalendar> createState() => _TimelineCalendarState();
}

class _TimelineCalendarState extends State<TimelineCalendar> {
  ScrollController? _scrollController;
  Timer? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scrollController != null) return;
    final controller = context.read<CalendarController>();
    final rangeStart = dateOnly(widget.days.first);
    final rangeEnd = addDays(dateOnly(widget.days.last), 1);
    final occurrences = controller.occurrencesForRange(rangeStart, rangeEnd);
    final timed = occurrences.where((item) => !item.event.allDay);
    var startHour = 7.25;
    if (timed.isNotEmpty) {
      final earliest = timed
          .map((item) {
            if (item.start.isBefore(rangeStart)) return 0.0;
            return minutesOfDay(item.start) / 60.0;
          })
          .reduce(math.min);
      startHour = (earliest - 1.25).clamp(5.0, 16.0);
    }
    _scrollController = ScrollController(
      initialScrollOffset: startHour * _hourHeight,
    );
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _scrollController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final days = widget.days;
    final rangeStart = dateOnly(days.first);
    final rangeEnd = addDays(dateOnly(days.last), 1);
    final occurrences = controller.occurrencesForRange(rangeStart, rangeEnd);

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
        children: [
          if (widget.showHeader)
            _WeekHeader(days: days, controller: controller),
          if (!widget.showHeader && days.length == 1)
            _DayContextHeader(day: days.first, controller: controller),
          _AllDayStrip(
            days: days,
            occurrences: occurrences,
            onEditEvent: widget.onEditEvent,
            onShowDay: widget.onShowDay,
          ),
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                controller: _scrollController,
                child: SizedBox(
                  height: 24 * _hourHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: _gutterWidth,
                        child: _TimeGutter(use24Hour: controller.use24Hour),
                      ),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final day in days)
                              Expanded(
                                child: _DayColumn(
                                  day: day,
                                  occurrences: occurrences,
                                  controller: controller,
                                  onEditEvent: widget.onEditEvent,
                                  onCreateAt: widget.onCreateAt,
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
          ),
        ],
      ),
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({required this.days, required this.controller});

  final List<DateTime> days;
  final CalendarController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 68,
      decoration: BoxDecoration(
        color: colors.surfaceMuted.withValues(alpha: 0.55),
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _gutterWidth,
            child: Center(
              child: Text(
                'WEEK',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: colors.textTertiary,
                ),
              ),
            ),
          ),
          for (final day in days)
            Expanded(
              child: _WeekHeaderDay(
                day: day,
                isToday: isSameDay(day, controller.today),
                isSelected: isSameDay(day, controller.selectedDate),
                isWeekend:
                    day.weekday == DateTime.saturday ||
                    day.weekday == DateTime.sunday,
                onTap: () => controller.selectDate(day),
              ),
            ),
        ],
      ),
    );
  }

}

class _DayContextHeader extends StatelessWidget {
  const _DayContextHeader({required this.day, required this.controller});

  final DateTime day;
  final CalendarController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final today = isSameDay(day, controller.today);
    return Container(
      height: 74,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: colors.surfaceMuted.withValues(alpha: 0.55),
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: today ? Brand.primaryGradient : null,
              color: today ? null : colors.primarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: today ? Colors.white : colors.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat('EEEE').format(day).toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  DateFormat('MMMM d, yyyy').format(day),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (today)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'TODAY',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: colors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekHeaderDay extends StatelessWidget {
  const _WeekHeaderDay({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.isWeekend,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final bool isWeekend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(10);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Material(
        color: isSelected && !isToday
            ? colors.primarySoft.withValues(alpha: 0.85)
            : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.06),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                DateFormat('EEE').format(day).toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: isWeekend ? colors.textTertiary : colors.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: isToday ? Brand.primaryGradient : null,
                  color: isToday ? null : Colors.transparent,
                  shape: BoxShape.circle,
                  border: isSelected && !isToday
                      ? Border.all(
                          color: colors.primary.withValues(alpha: 0.45),
                        )
                      : null,
                ),
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: isToday
                        ? Colors.white
                        : (isSelected ? colors.primary : colors.textPrimary),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllDayStrip extends StatelessWidget {
  const _AllDayStrip({
    required this.days,
    required this.occurrences,
    required this.onEditEvent,
    required this.onShowDay,
  });

  final List<DateTime> days;
  final List<EventOccurrence> occurrences;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onShowDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _gutterWidth,
            child: Center(
              child: Text(
                'ALL DAY',
                style: TextStyle(
                  fontSize: 8.8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: colors.textTertiary,
                ),
              ),
            ),
          ),
          for (final day in days)
            Expanded(
              child: _AllDayCell(
                day: day,
                compact: days.length > 1,
                events: occurrences
                    .where(
                      (item) =>
                          item.event.allDay &&
                          item.start.isBefore(addDays(dateOnly(day), 1)) &&
                          item.end.isAfter(dateOnly(day)),
                    )
                    .toList(),
                onEditEvent: onEditEvent,
                onShowDay: onShowDay,
              ),
            ),
        ],
      ),
    );
  }
}

class _AllDayCell extends StatelessWidget {
  const _AllDayCell({
    required this.day,
    required this.compact,
    required this.events,
    required this.onEditEvent,
    required this.onShowDay,
  });

  final DateTime day;
  final bool compact;
  final List<EventOccurrence> events;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onShowDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: colors.border.withValues(alpha: 0.8)),
        ),
      ),
      child: events.isEmpty
          ? const SizedBox.expand()
          : LayoutBuilder(
              builder: (context, constraints) {
                if (compact) {
                  return Row(
                    children: [
                      Expanded(
                        child: _AllDayChip(
                          occurrence: events.first,
                          accent: controller.colorForEvent(events.first.event),
                          sourceIcon: events.first.event.isSynced
                              ? controller.iconForEvent(events.first.event)
                              : null,
                          onTap: () => onEditEvent(events.first.event),
                        ),
                      ),
                      if (events.length > 1)
                        _OverflowCount(
                          count: events.length - 1,
                          onTap: () => onShowDay(day),
                        ),
                    ],
                  );
                }

                const chipMinWidth = 138.0;
                final capacity = math.max(
                  1,
                  ((constraints.maxWidth + 6) / (chipMinWidth + 6)).floor(),
                );
                final visible = events.take(capacity).toList();
                final hidden = events.length - visible.length;
                return Row(
                  children: [
                    for (final occurrence in visible)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: hidden > 0 || occurrence != visible.last
                                ? 5
                                : 0,
                          ),
                          child: _AllDayChip(
                            occurrence: occurrence,
                            accent: controller.colorForEvent(occurrence.event),
                            sourceIcon: occurrence.event.isSynced
                                ? controller.iconForEvent(occurrence.event)
                                : null,
                            onTap: () => onEditEvent(occurrence.event),
                          ),
                        ),
                      ),
                    if (hidden > 0)
                      _OverflowCount(
                        count: hidden,
                        onTap: () => onShowDay(day),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({
    required this.occurrence,
    required this.accent,
    required this.sourceIcon,
    required this.onTap,
  });

  final EventOccurrence occurrence;
  final Color accent;
  final IconData? sourceIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = context.categoryForeground(accent);
    return Tooltip(
      message: occurrence.event.title,
      child: Material(
        color: Color.alphaBlend(
          accent.withValues(alpha: context.isDark ? 0.22 : 0.14),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 25,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: Row(
                children: [
                  if (sourceIcon != null)
                    Icon(sourceIcon, size: 11.5, color: fg)
                  else
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: fg,
                        shape: BoxShape.circle,
                      ),
                    ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      occurrence.event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.05,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverflowCount extends StatelessWidget {
  const _OverflowCount({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: 'Show all events',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            child: Text(
              '+$count',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeGutter extends StatelessWidget {
  const _TimeGutter({required this.use24Hour});

  final bool use24Hour;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: Column(
        children: [
          for (var hour = 0; hour < 24; hour++)
            SizedBox(
              height: _hourHeight,
              child: Align(
                alignment: Alignment.topRight,
                child: Transform.translate(
                  offset: const Offset(0, -6),
                  child: Text(
                    formatHourLabel(hour, use24Hour: use24Hour),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textTertiary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.day,
    required this.occurrences,
    required this.controller,
    required this.onEditEvent,
    required this.onCreateAt,
  });

  final DateTime day;
  final List<EventOccurrence> occurrences;
  final CalendarController controller;
  final ValueChanged<CalendarEvent> onEditEvent;
  final ValueChanged<DateTime> onCreateAt;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dayStart = dateOnly(day);
    final dayEnd = addDays(dayStart, 1);
    final isToday = isSameDay(day, controller.today);
    final dayOccurrences = occurrences
        .where(
          (item) =>
              !item.event.allDay &&
              item.start.isBefore(dayEnd) &&
              item.end.isAfter(dayStart),
        )
        .toList();
    final layouts = layoutTimedEvents(dayOccurrences, day);

    final background = isToday
        ? Color.alphaBlend(
            colors.primary.withValues(alpha: context.isDark ? 0.075 : 0.032),
            colors.surface,
          )
        : colors.surface;

    return Container(
      decoration: BoxDecoration(
        color: background,
        border: Border(
          left: BorderSide(color: colors.border.withValues(alpha: 0.8)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final usableWidth = math.max(0.0, constraints.maxWidth - 5);

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              const Positioned.fill(child: _HourLines()),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final rawMinutes =
                        details.localPosition.dy / _hourHeight * 60;
                    final snapped = ((rawMinutes / 30).round() * 30).clamp(
                      0,
                      23 * 60 + 30,
                    );
                    onCreateAt(
                      DateTime(
                        day.year,
                        day.month,
                        day.day,
                        snapped ~/ 60,
                        snapped % 60,
                      ),
                    );
                  },
                ),
              ),
              for (final layout in layouts)
                _positionedBlock(
                  context,
                  layout,
                  usableWidth: usableWidth,
                  dayStart: dayStart,
                  dayEnd: dayEnd,
                ),
              if (isToday)
                _NowIndicator(
                  minutes: minutesOfDay(controller.now()).toDouble(),
                  accent: colors.accent,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _positionedBlock(
    BuildContext context,
    TimedEventLayout layout, {
    required double usableWidth,
    required DateTime dayStart,
    required DateTime dayEnd,
  }) {
    final width = usableWidth / layout.columnCount;
    final occurrence = layout.occurrence;
    final start = occurrence.start.isBefore(dayStart)
        ? dayStart
        : occurrence.start;
    final end = occurrence.end.isAfter(dayEnd) ? dayEnd : occurrence.end;
    final startMinutes = minutesOfDay(start);
    final endMinutes = minutesOfDay(end);
    final top = startMinutes / 60 * _hourHeight + 1.5;
    final height = math.max(
      24.0,
      (endMinutes - startMinutes) / 60 * _hourHeight - 3,
    );
    final controller = context.read<CalendarController>();
    final event = occurrence.event;
    final left = 2.5 + layout.column * width;
    return Positioned(
      top: top,
      left: left,
      width: math.max(14.0, width - 2),
      height: height,
      child: _TimelineEventCard(
        occurrence: occurrence,
        accent: controller.colorForEvent(event),
        sourceIcon: event.isSynced ? controller.iconForEvent(event) : null,
        sourceName: controller.connectionForEvent(event)?.name,
        use24Hour: controller.use24Hour,
        onTap: () => onEditEvent(event),
      ),
    );
  }
}

class _HourLines extends StatelessWidget {
  const _HourLines();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        for (var halfHour = 0; halfHour < 48; halfHour++)
          SizedBox(
            height: _hourHeight / 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: colors.border.withValues(
                      alpha: halfHour.isEven ? 0.8 : 0.32,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _NowIndicator extends StatelessWidget {
  const _NowIndicator({required this.minutes, required this.accent});

  final double minutes;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final top = minutes / 60 * _hourHeight;
    return Positioned(
      top: top - 0.75,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 7,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            Expanded(child: Container(height: 1.5, color: accent)),
          ],
        ),
      ),
    );
  }
}

class _TimelineEventCard extends StatelessWidget {
  const _TimelineEventCard({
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
    final fill = Color.alphaBlend(
      accent.withValues(alpha: context.isDark ? 0.32 : 0.19),
      colors.surface,
    );
    final timeLabel = formatEventTime(occurrence, use24Hour: use24Hour);
    final tooltip = sourceName == null
        ? '${event.title}\n$timeLabel'
        : '${event.title}\n$timeLabel\n$sourceName';

    return EventContextMenuRegion(
      event: event,
      onEdit: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          final showTime = height >= 52;
          final showLocation = height >= 80 && event.location.trim().isNotEmpty;
          final maxLines = height >= 80 ? 3 : (height >= 40 ? 2 : 1);

          return Tooltip(
            message: tooltip,
            waitDuration: const Duration(milliseconds: 650),
            child: Material(
              color: fill,
              borderRadius: BorderRadius.circular(9),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: accent.withValues(
                        alpha: context.isDark ? 0.52 : 0.34,
                      ),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 4,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 5, 3),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        event.title,
                                        maxLines: maxLines,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          height: 1.2,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.05,
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Tooltip(
                                      message: 'Edit event',
                                      child: IconButton(
                                        onPressed: onTap,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 24,
                                          minHeight: 24,
                                          maxWidth: 24,
                                          maxHeight: 24,
                                        ),
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 14,
                                          color: fg,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (showTime)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    children: [
                                      if (sourceIcon != null) ...[
                                        Icon(sourceIcon, size: 10.5, color: fg),
                                        const SizedBox(width: 3),
                                      ],
                                      Flexible(
                                        child: Text(
                                          timeLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            height: 1.2,
                                            fontWeight: FontWeight.w700,
                                            color: fg,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (showLocation)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.place_outlined,
                                        size: 11.5,
                                        color: colors.textSecondary,
                                      ),
                                      const SizedBox(width: 2),
                                      Expanded(
                                        child: Text(
                                          event.location,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            height: 1.15,
                                            fontWeight: FontWeight.w600,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
