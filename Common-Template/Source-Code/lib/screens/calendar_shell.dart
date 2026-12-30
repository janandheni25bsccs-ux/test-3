import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../models/calendar_view_mode.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/agenda_view.dart';
import '../widgets/calendar_connections.dart';
import '../widgets/calendar_management_dashboard.dart';
import '../widgets/day_agenda_sheet.dart';
import '../widgets/event_editor_dialog.dart';
import '../widgets/focus_schedule_dialog.dart';
import '../widgets/meeting_slot_dialog.dart';
import '../widgets/mobile_month.dart';
import '../widgets/mobile_schedule.dart';
import '../widgets/month_view.dart';
import '../widgets/schedule_rail.dart';
import '../widgets/search_dialog.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/sidebar.dart';
import '../widgets/timeline_view.dart';
import '../widgets/top_navigation.dart';
import '../widgets/reminder_monitor.dart';
import '../widgets/unified_calendar_bar.dart';

/// The responsive application shell. It composes the persistent sidebar (or
/// drawer on smaller screens), top navigation, the active calendar view, an
/// optional day rail on wide screens, and mobile bottom navigation.
class CalendarShell extends StatefulWidget {
  const CalendarShell({super.key});

  @override
  State<CalendarShell> createState() => _CalendarShellState();
}

class _CalendarShellState extends State<CalendarShell> {
  static const double _sidebarWidth = 264;
  static const double _railWidth = 322;
  static const double _persistentSidebarBreakpoint = 1060;
  static const double _railBreakpoint = 1400;
  static const double _mobileBreakpoint = 760;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _showDashboard = false;

  void _openDrawer() {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold != null && scaffold.hasDrawer) scaffold.openDrawer();
  }

  void _closeDrawer() {
    _scaffoldKey.currentState?.closeDrawer();
  }

  Future<void> _newEvent({DateTime? date, TimeOfDay? start}) {
    final controller = context.read<CalendarController>();
    return showEventEditor(
      context,
      initialDate: date ?? controller.selectedDate,
      initialStart: start,
    );
  }

  Future<void> _editEvent(CalendarEvent event) {
    return showEventEditor(context, event: event);
  }

  Future<void> _showDay(DateTime day) => showDayAgendaSheet(context, day);

  Future<void> _openSearch() => showSearchDialog(context);

  Future<void> _openSettings() => showSettingsSheet(context);

  Future<void> _connectCalendar() => showConnectCalendarDialog(context);

  Future<void> _findMeetingTime() => showMeetingSlotDialog(context);

  Future<void> _planFocus() => showFocusScheduleDialog(context);

  void _toggleTheme() {
    final controller = context.read<CalendarController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    controller.toggleColorScheme(isDark);
  }

  void _openDashboard() => setState(() => _showDashboard = true);

  void _setViewMode(CalendarViewMode mode) {
    setState(() => _showDashboard = false);
    context.read<CalendarController>().setViewMode(mode);
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts(
    CalendarController controller,
  ) {
    void search() => _openSearch();
    return <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyN): () => _newEvent(),
      const SingleActivator(LogicalKeyboardKey.keyF): () => _findMeetingTime(),
      const SingleActivator(LogicalKeyboardKey.keyP): () => _planFocus(),
      const SingleActivator(LogicalKeyboardKey.keyT): controller.goToToday,
      const SingleActivator(LogicalKeyboardKey.keyM): () =>
          _setViewMode(CalendarViewMode.month),
      const SingleActivator(LogicalKeyboardKey.keyW): () =>
          _setViewMode(CalendarViewMode.week),
      const SingleActivator(LogicalKeyboardKey.keyD): () =>
          _setViewMode(CalendarViewMode.day),
      const SingleActivator(LogicalKeyboardKey.keyA): () =>
          _setViewMode(CalendarViewMode.agenda),
      const SingleActivator(LogicalKeyboardKey.arrowLeft): controller.previous,
      const SingleActivator(LogicalKeyboardKey.arrowRight): controller.next,
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): search,
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): search,
      const SingleActivator(LogicalKeyboardKey.keyF, control: true): search,
      const SingleActivator(LogicalKeyboardKey.slash): search,
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CalendarController>();
    final width = MediaQuery.sizeOf(context).width;
    final persistentSidebar = width >= _persistentSidebarBreakpoint;
    final showRail = width >= _railBreakpoint;
    final isMobile = width < _mobileBreakpoint;
    final showViewSwitcher = !persistentSidebar && !isMobile;

    final sidebar = Sidebar(
      onNewEvent: () => _newEvent(),
      onPlanFocus: _planFocus,
      onOpenSettings: _openSettings,
      onConnectCalendar: _connectCalendar,
      onOpenDashboard: _openDashboard,
      dashboardActive: _showDashboard,
      onSelectMode: _setViewMode,
    );

    final workspace = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TopNavigation(
          showMenuButton: !persistentSidebar,
          onMenu: _openDrawer,
          onSearch: _openSearch,
          onSettings: _openSettings,
          onToggleTheme: _toggleTheme,
          pageLabel: _showDashboard ? 'Calendars' : null,
          pageBadge: _showDashboard ? 'Management' : null,
        ),
        if (!_showDashboard)
          CalendarToolbar(
            isMobile: isMobile,
            showViewSwitcher: showViewSwitcher,
            onFindTime: _findMeetingTime,
            onPlanFocus: _planFocus,
            onNewEvent: () => _newEvent(),
          ),
        if (!_showDashboard && controller.connections.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 16 : 26,
              0,
              isMobile ? 16 : 26,
              10,
            ),
            child: const UnifiedCalendarBar(),
          ),
        Expanded(
          child: _showDashboard
              ? CalendarManagementDashboard(
                  onConnectCalendar: _connectCalendar,
                  onManageSettings: _openSettings,
                  onShowDay: _showDay,
                  onAddEvent: (day) => _newEvent(date: day),
                  onEditEvent: _editEvent,
                )
              : _buildBody(
                  context,
                  controller,
                  isMobile: isMobile,
                  showRail: showRail,
                ),
        ),
      ],
    );

    final scaffold = Scaffold(
      key: _scaffoldKey,
      backgroundColor: context.colors.canvas,
      drawer: persistentSidebar
          ? null
          : Drawer(
              width: math.min(310, width * 0.86),
              backgroundColor: Brand.sidebar,
              surfaceTintColor: Colors.transparent,
              elevation: 18,
              shape: const RoundedRectangleBorder(),
              child: Sidebar(
                onNewEvent: () => _newEvent(),
                onPlanFocus: _planFocus,
                onOpenSettings: _openSettings,
                onConnectCalendar: _connectCalendar,
                onOpenDashboard: _openDashboard,
                dashboardActive: _showDashboard,
                onSelectMode: _setViewMode,
                onClose: _closeDrawer,
              ),
            ),
      body: ReminderMonitor(
        child: persistentSidebar
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: _sidebarWidth, child: sidebar),
                  Expanded(child: workspace),
                ],
              )
            : workspace,
      ),
      bottomNavigationBar: isMobile
          ? _MobileBottomNav(
              controller: controller,
              onSelectMode: _setViewMode,
              onSettings: _openSettings,
            )
          : null,
      floatingActionButton: isMobile
          ? _MobileNewEventButton(onTap: () => _newEvent())
          : null,
      floatingActionButtonLocation: isMobile
          ? FloatingActionButtonLocation.endFloat
          : null,
    );

    return CallbackShortcuts(
      bindings: _shortcuts(controller),
      child: Focus(autofocus: true, child: scaffold),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CalendarController controller, {
    required bool isMobile,
    required bool showRail,
  }) {
    final mode = controller.viewMode;

    if (isMobile) {
      switch (mode) {
        case CalendarViewMode.month:
          return MobileMonthView(
            onShowDay: _showDay,
            onAddEvent: (day) => _newEvent(date: day),
            onEditEvent: _editEvent,
          );
        case CalendarViewMode.week:
          return MobileWeekView(
            onEditEvent: _editEvent,
            onAddEvent: (day) => _newEvent(date: day),
          );
        case CalendarViewMode.day:
          return DayAgendaList(
            day: controller.anchorDate,
            onEditEvent: _editEvent,
            onAddEvent: (day) => _newEvent(date: day),
          );
        case CalendarViewMode.agenda:
          return AgendaView(
            expanded: true,
            bottomInset: 82,
            onEditEvent: _editEvent,
            onAddEvent: (day) => _newEvent(date: day),
          );
      }
    }

    Widget primary;
    switch (mode) {
      case CalendarViewMode.month:
        primary = MonthView(
          expanded: true,
          compact: false,
          onShowDay: _showDay,
          onAddEvent: (day) => _newEvent(date: day),
          onEditEvent: _editEvent,
        );
        break;
      case CalendarViewMode.week:
        primary = WeekTimelineView(
          onEditEvent: _editEvent,
          onCreateAt: (dateTime) => _newEvent(
            date: dateTime,
            start: TimeOfDay(hour: dateTime.hour, minute: dateTime.minute),
          ),
          onShowDay: _showDay,
        );
        break;
      case CalendarViewMode.day:
        primary = _CappedWidth(
          maxWidth: 940,
          child: DayTimelineView(
            onEditEvent: _editEvent,
            onCreateAt: (dateTime) => _newEvent(
              date: dateTime,
              start: TimeOfDay(hour: dateTime.hour, minute: dateTime.minute),
            ),
            onShowDay: _showDay,
          ),
        );
        break;
      case CalendarViewMode.agenda:
        primary = _CappedWidth(
          maxWidth: 980,
          child: AgendaView(
            expanded: true,
            onEditEvent: _editEvent,
            onAddEvent: (day) => _newEvent(date: day),
          ),
        );
        break;
    }

    final horizontal = isMobile ? 16.0 : 26.0;

    if (showRail) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontal, 2, 18, 22),
              child: primary,
            ),
          ),
          SizedBox(
            width: _railWidth,
            child: ScheduleRail(
              onEditEvent: _editEvent,
              onAddEvent: (day) => _newEvent(date: day),
            ),
          ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontal,
        2,
        horizontal,
        isMobile ? 12 : 22,
      ),
      child: primary,
    );
  }
}

/// Centres content at a comfortable reading width while keeping tight height
/// constraints intact for views that scroll internally.
class _CappedWidth extends StatelessWidget {
  const _CappedWidth({required this.maxWidth, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, maxWidth);
        return Center(
          child: SizedBox(
            width: width,
            height: constraints.maxHeight,
            child: child,
          ),
        );
      },
    );
  }
}

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({
    required this.controller,
    required this.onSelectMode,
    required this.onSettings,
  });

  final CalendarController controller;
  final ValueChanged<CalendarViewMode> onSelectMode;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.3 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (final mode in CalendarViewMode.values)
                Expanded(
                  child: _BottomNavItem(
                    icon: mode.icon,
                    label: mode.label,
                    active: controller.viewMode == mode,
                    onTap: () => onSelectMode(mode),
                  ),
                ),
              Expanded(
                child: _BottomNavItem(
                  icon: Icons.tune_rounded,
                  label: 'Settings',
                  active: false,
                  onTap: onSettings,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.04),
          splashColor: colors.primary.withValues(alpha: 0.08),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                width: 44,
                height: 29,
                decoration: BoxDecoration(
                  color: active ? colors.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: active ? colors.primary : colors.textTertiary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10,
                  height: 1,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: active ? colors.primary : colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileNewEventButton extends StatelessWidget {
  const _MobileNewEventButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Tooltip(
      message: 'New event (N)',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Brand.indigo.withValues(alpha: 0.36),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
              gradient: Brand.primaryGradient,
              borderRadius: BorderRadius.all(Radius.circular(24)),
            ),
            child: InkWell(
              onTap: onTap,
              splashColor: Colors.white.withValues(alpha: 0.16),
              child: const SizedBox(
                height: 48,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(15, 0, 18, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 21, color: Colors.white),
                      SizedBox(width: 6),
                      Text(
                        'New event',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
