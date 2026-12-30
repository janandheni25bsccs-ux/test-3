import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../models/calendar_view_mode.dart';
import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'account_actions.dart';
import 'app_logo.dart';

enum _AccountAction { settings, signOut }

/// Top navigation bar: breadcrumb/brand, global search and quick actions.
class TopNavigation extends StatelessWidget {
  const TopNavigation({
    super.key,
    required this.showMenuButton,
    required this.onMenu,
    required this.onSearch,
    required this.onSettings,
    required this.onToggleTheme,
    this.pageLabel,
    this.pageBadge,
  });

  final bool showMenuButton;
  final VoidCallback onMenu;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  final VoidCallback onToggleTheme;
  final String? pageLabel;
  final String? pageBadge;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final user = context.watch<AuthController>().currentUser;
    final width = MediaQuery.sizeOf(context).width;
    final isCompactPhone = width < 370;

    return SafeArea(
      bottom: false,
      child: Container(
        height: 60,
        padding: EdgeInsets.symmetric(horizontal: width < 760 ? 10 : 26),
        decoration: BoxDecoration(
          color: colors.canvas,
          border: Border(
            bottom: BorderSide(color: colors.border.withValues(alpha: 0.7)),
          ),
        ),
        child: Row(
          children: [
            if (showMenuButton) ...[
              _HeaderIconButton(
                icon: Icons.menu_rounded,
                tooltip: 'Open sidebar',
                onTap: onMenu,
                size: 40,
              ),
              SizedBox(width: isCompactPhone ? 4 : 8),
              if (!isCompactPhone) ...[
                const BrandMark(size: 30, radius: 10),
                const SizedBox(width: 9),
                BrandWordmark(
                  fontSize: 17,
                  color: colors.textPrimary,
                  accentColor: colors.primary,
                ),
              ] else
                BrandMark(size: 32, radius: 10),
            ] else ...[
              Text(
                'Workspace',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textTertiary,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: colors.textTertiary,
                ),
              ),
              Text(
                pageLabel ?? 'Calendar',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  pageBadge ?? '${controller.viewMode.label} view',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (width >= 760)
              _SearchTrigger(width: width >= 1180 ? 300 : 220, onTap: onSearch)
            else
              _HeaderIconButton(
                icon: Icons.search_rounded,
                tooltip: 'Search events',
                onTap: onSearch,
                size: 38,
              ),
            const SizedBox(width: 6),
            if (width >= 760) ...[
              _HeaderIconButton(
                icon: context.isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                tooltip: context.isDark
                    ? 'Switch to light mode'
                    : 'Switch to dark mode',
                onTap: onToggleTheme,
                size: 38,
              ),
              const SizedBox(width: 8),
            ],
            PopupMenuButton<_AccountAction>(
              key: const Key('account-menu-button'),
              tooltip: 'Account menu',
              position: PopupMenuPosition.under,
              offset: const Offset(0, 10),
              padding: EdgeInsets.zero,
              color: colors.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 14,
              constraints: const BoxConstraints(minWidth: 244, maxWidth: 280),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.border),
              ),
              onSelected: (action) {
                switch (action) {
                  case _AccountAction.settings:
                    onSettings();
                  case _AccountAction.signOut:
                    confirmSignOut(context);
                }
              },
              itemBuilder: (menuContext) => [
                PopupMenuItem<_AccountAction>(
                  enabled: false,
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          gradient: Brand.avatarGradient,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          accountInitials(user),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              user?.name ?? 'CalendarCraft',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              user?.email ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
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
                const PopupMenuDivider(height: 1),
                PopupMenuItem<_AccountAction>(
                  value: _AccountAction.settings,
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 17,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Settings & appearance',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem<_AccountAction>(
                  value: _AccountAction.signOut,
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        size: 17,
                        color: colors.danger,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Sign out',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: Brand.avatarGradient,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  accountInitials(user),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 38,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.surfaceHover,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: 20, color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _SearchTrigger extends StatelessWidget {
  const _SearchTrigger({required this.width, required this.onTap});

  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(12);
    return SizedBox(
      width: width,
      height: 38,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.surfaceHover.withValues(alpha: 0.7),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: colors.textTertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Search events, places…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceMuted,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    'Ctrl K',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: colors.textTertiary,
                      height: 1.1,
                    ),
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

/// Period heading, navigation controls, view switcher and primary action.
class CalendarToolbar extends StatelessWidget {
  const CalendarToolbar({
    super.key,
    required this.isMobile,
    required this.showViewSwitcher,
    required this.onFindTime,
    required this.onPlanFocus,
    required this.onNewEvent,
  });

  final bool isMobile;
  final bool showViewSwitcher;
  final VoidCallback onFindTime;
  final VoidCallback onPlanFocus;
  final VoidCallback onNewEvent;

  String _summary(CalendarController controller) {
    List<EventOccurrence> occurrences;
    switch (controller.viewMode) {
      case CalendarViewMode.month:
        occurrences = controller.occurrencesForMonth(controller.anchorDate);
        break;
      case CalendarViewMode.week:
        occurrences = controller.occurrencesForWeek(controller.anchorDate);
        break;
      case CalendarViewMode.day:
        occurrences = controller.occurrencesForDay(controller.anchorDate);
        break;
      case CalendarViewMode.agenda:
        occurrences = controller.agendaOccurrences(limit: 500);
        break;
    }
    if (occurrences.isEmpty) {
      return controller.viewMode == CalendarViewMode.agenda
          ? 'Nothing on the horizon yet'
          : 'A little breathing room — nothing scheduled';
    }
    final timed = occurrences.where((occurrence) => !occurrence.event.allDay);
    final planned = timed.fold<Duration>(
      Duration.zero,
      (total, occurrence) => total + occurrence.duration,
    );
    final countLabel =
        '${occurrences.length} event${occurrences.length == 1 ? '' : 's'}';
    if (timed.isEmpty) {
      return '$countLabel · all day';
    }
    final prefix = controller.viewMode == CalendarViewMode.agenda
        ? 'upcoming'
        : 'planned';
    return '$countLabel · ${formatDurationCompact(planned)} $prefix';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final title = periodTitleFor(
      controller.viewMode,
      controller.anchorDate,
      controller.weekStartsOn,
    );
    final subtitle = _summary(controller);
    final horizontal = isMobile ? 16.0 : 26.0;
    final showNav = controller.viewMode != CalendarViewMode.agenda;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'InstrumentSerif',
            fontSize: isMobile ? 30 : 36,
            height: 1.04,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
      ],
    );

    final periodControls = showNav ? _NavGroup(controller: controller) : null;

    Widget buildDesktopRow() {
      return LayoutBuilder(
        builder: (context, constraints) {
          // The full row is already dense on narrow desktops; when space is
          // tight the sidebar keeps a focus entry alongside this toolbar.
          final showFocus = constraints.maxWidth >= 840;
          return Row(
            children: [
              Expanded(child: titleBlock),
              if (showViewSwitcher) ...[
                _ViewSwitcher(
                  current: controller.viewMode,
                  onChanged: controller.setViewMode,
                ),
                const SizedBox(width: 12),
              ],
              if (periodControls != null) ...[
                periodControls,
                const SizedBox(width: 10),
              ] else
                const SizedBox(width: 2),
              if (showFocus) ...[
                _FocusTimeButton(onTap: onPlanFocus),
                const SizedBox(width: 8),
              ],
              _FindTimeButton(onTap: onFindTime),
              const SizedBox(width: 8),
              _NewEventButton(onTap: onNewEvent),
            ],
          );
        },
      );
    }

    if (isMobile) {
      final compactFind = MediaQuery.sizeOf(context).width < 350;
      return Padding(
        padding: EdgeInsets.fromLTRB(horizontal, 10, horizontal, 12),
        child: _ToolbarSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 8),
                  _FocusTimeButton(onTap: onPlanFocus, compact: true),
                  const SizedBox(width: 6),
                  _FindTimeButton(onTap: onFindTime, compact: compactFind),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ?periodControls,
                  const Spacer(),
                  _FilterStatus(controller: controller),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (showViewSwitcher) {
      // Tablet: the view switcher gets its own line so nothing feels cramped.
      return Padding(
        padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 12),
        child: _ToolbarSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 10),
                  _FocusTimeButton(onTap: onPlanFocus),
                  const SizedBox(width: 8),
                  _FindTimeButton(onTap: onFindTime),
                  const SizedBox(width: 8),
                  _NewEventButton(onTap: onNewEvent),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _ViewSwitcher(
                    current: controller.viewMode,
                    onChanged: controller.setViewMode,
                  ),
                  const Spacer(),
                  ?periodControls,
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 12),
      child: _ToolbarSurface(child: buildDesktopRow()),
    );
  }
}

class _ToolbarSurface extends StatelessWidget {
  const _ToolbarSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: context.isDark ? 0.92 : 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDark ? 0.20 : 0.045,
            ),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _FilterStatus extends StatelessWidget {
  const _FilterStatus({required this.controller});

  final CalendarController controller;

  @override
  Widget build(BuildContext context) {
    final hidden = controller.hiddenCategoryIds.length;
    if (hidden == 0) return const SizedBox.shrink();
    final colors = context.colors;
    return GestureDetector(
      onTap: controller.showAllCategories,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: colors.primarySoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '$hidden hidden · Show all',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: colors.primary,
          ),
        ),
      ),
    );
  }
}

class _ViewSwitcher extends StatelessWidget {
  const _ViewSwitcher({required this.current, required this.onChanged});

  final CalendarViewMode current;
  final ValueChanged<CalendarViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in CalendarViewMode.values)
            _ViewSwitcherItem(
              mode: mode,
              active: current == mode,
              onTap: () => onChanged(mode),
            ),
        ],
      ),
    );
  }
}

class _ViewSwitcherItem extends StatelessWidget {
  const _ViewSwitcherItem({
    required this.mode,
    required this.active,
    required this.onTap,
  });

  final CalendarViewMode mode;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(9);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Material(
        color: active ? colors.surface : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: context.isDark ? 0.25 : 0.06,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  mode.icon,
                  size: 15.5,
                  color: active ? colors.primary : colors.textSecondary,
                ),
                const SizedBox(width: 5),
                Text(
                  mode.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: active ? colors.textPrimary : colors.textSecondary,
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

class _NavGroup extends StatelessWidget {
  const _NavGroup({required this.controller});

  final CalendarController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(12);
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius,
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _NavIconButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Previous',
              onTap: controller.previous,
            ),
            Container(width: 1, height: 18, color: colors.border),
            Tooltip(
              message: 'Jump to today (T)',
              child: InkWell(
                onTap: controller.goToToday,
                hoverColor: colors.surfaceHover,
                child: Container(
                  height: 38,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: Text(
                    'Today',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            Container(width: 1, height: 18, color: colors.border),
            _NavIconButton(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Next',
              onTap: controller.next,
            ),
          ],
        ),
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        hoverColor: colors.surfaceHover,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, size: 20, color: colors.textSecondary),
        ),
      ),
    );
  }
}

class _FocusTimeButton extends StatelessWidget {
  const _FocusTimeButton({required this.onTap, this.compact = false});

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(12);
    return Tooltip(
      message: 'Auto-schedule focus (P)',
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('focus-time-button'),
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.06),
          child: SizedBox(
            height: 40,
            width: compact ? 40 : null,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.center_focus_strong_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    Text(
                      'Focus time',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FindTimeButton extends StatelessWidget {
  const _FindTimeButton({required this.onTap, this.compact = false});

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(12);
    return Tooltip(
      message: 'Find a time (F)',
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('find-time-button'),
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.06),
          child: SizedBox(
            height: 40,
            width: compact ? 40 : null,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 17,
                    color: colors.primary,
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    Text(
                      'Find a time',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewEventButton extends StatelessWidget {
  const _NewEventButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Tooltip(
      message: 'New event (N)',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Brand.indigo.withValues(alpha: 0.28),
              blurRadius: 14,
              offset: const Offset(0, 6),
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
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            child: InkWell(
              onTap: onTap,
              child: const SizedBox(
                height: 40,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 18, color: Colors.white),
                      SizedBox(width: 5),
                      Text(
                        'New event',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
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
