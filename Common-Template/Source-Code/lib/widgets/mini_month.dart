import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';

/// Compact month picker shown in the sidebar for quick date jumping.
class MiniMonth extends StatefulWidget {
  const MiniMonth({super.key, this.onDateSelected});

  final VoidCallback? onDateSelected;

  @override
  State<MiniMonth> createState() => _MiniMonthState();
}

class _MiniMonthState extends State<MiniMonth> {
  late DateTime _visibleMonth;
  late DateTime _lastAnchorMonth;

  @override
  void initState() {
    super.initState();
    final anchor = context.read<CalendarController>().anchorDate;
    _lastAnchorMonth = DateTime(anchor.year, anchor.month);
    _visibleMonth = _lastAnchorMonth;
  }

  @override
  void didUpdateWidget(covariant MiniMonth oldWidget) {
    super.didUpdateWidget(oldWidget);
    final anchor = context.read<CalendarController>().anchorDate;
    final anchorMonth = DateTime(anchor.year, anchor.month);
    if (anchorMonth != _lastAnchorMonth) {
      // The main calendar moved to another month: follow it. Browsing with the
      // mini chevrons leaves the anchor untouched, so the local month sticks.
      _lastAnchorMonth = anchorMonth;
      _visibleMonth = anchorMonth;
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _visibleMonth = addMonths(_visibleMonth, delta);
    });
  }

  void _selectDate(DateTime date) {
    final controller = context.read<CalendarController>();
    controller.goToDate(date);
    setState(() {
      _visibleMonth = DateTime(date.year, date.month);
      _lastAnchorMonth = _visibleMonth;
    });
    widget.onDateSelected?.call();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CalendarController>();

    final days = monthGridDays(_visibleMonth, controller.weekStartsOn);
    final occurrences = controller.occurrencesForRange(
      days.first,
      addDays(days.last, 1),
    );
    final eventDays = <String>{};
    for (final occurrence in occurrences) {
      final start = dateOnly(occurrence.start);
      final end = dateOnly(occurrence.end);
      if (occurrence.event.allDay) {
        var cursor = start;
        while (cursor.isBefore(end)) {
          eventDays.add(dateKey(cursor));
          cursor = addDays(cursor, 1);
        }
      } else {
        eventDays.add(dateKey(start));
      }
    }

    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('MMMM yyyy').format(_visibleMonth),
                    style: const TextStyle(
                      color: Brand.sidebarText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                _MiniNavButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Previous month',
                  onTap: () => _changeMonth(-1),
                ),
                const SizedBox(width: 2),
                _MiniNavButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Next month',
                  onTap: () => _changeMonth(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final day in days.take(7))
                Expanded(
                  child: Center(
                    child: Text(
                      DateFormat('EEEEE').format(day),
                      style: TextStyle(
                        color: Brand.sidebarMuted.withValues(alpha: 0.85),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var row = 0; row < 6; row++)
            Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final date = days[row * 7 + column];
                        return _MiniDayCell(
                          date: date,
                          inMonth: isSameMonth(date, _visibleMonth),
                          isToday: isSameDay(date, controller.today),
                          isSelected: isSameDay(date, controller.selectedDate),
                          hasEvents: eventDays.contains(dateKey(date)),
                          onTap: () => _selectDate(date),
                        );
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MiniNavButton extends StatelessWidget {
  const _MiniNavButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          hoverColor: Colors.white.withValues(alpha: 0.08),
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(icon, size: 18, color: Brand.sidebarMuted),
          ),
        ),
      ),
    );
  }
}

class _MiniDayCell extends StatelessWidget {
  const _MiniDayCell({
    required this.date,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.hasEvents,
    required this.onTap,
  });

  final DateTime date;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final bool hasEvents;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Color background = Colors.transparent;
    Color foreground = inMonth
        ? Brand.sidebarText.withValues(alpha: 0.88)
        : Brand.sidebarMuted.withValues(alpha: 0.42);
    BorderSide borderSide = BorderSide.none;

    if (isSelected) {
      background = const Color(0xFF6B6BF3);
      foreground = Colors.white;
    } else if (isToday) {
      background = Brand.sidebarAccent.withValues(alpha: 0.14);
      foreground = Brand.sidebarAccent;
      borderSide = BorderSide(
        color: Brand.sidebarAccent.withValues(alpha: 0.65),
        width: 1.1,
      );
    }

    final dotColor = isSelected
        ? Colors.white
        : (inMonth
              ? const Color(0xFFF3A27F)
              : Brand.sidebarMuted.withValues(alpha: 0.45));

    return SizedBox(
      height: 34,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: Material(
              color: background,
              shape: CircleBorder(side: borderSide),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                hoverColor: Colors.white.withValues(alpha: 0.10),
                splashColor: Colors.white.withValues(alpha: 0.12),
                child: Center(
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      color: foreground,
                      fontSize: 11.5,
                      fontWeight: isSelected || isToday
                          ? FontWeight.w800
                          : FontWeight.w600,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (hasEvents)
            Positioned(
              bottom: 1,
              child: Container(
                width: 3.5,
                height: 3.5,
                decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}
