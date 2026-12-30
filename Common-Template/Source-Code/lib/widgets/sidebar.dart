import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_category.dart';
import '../models/calendar_connection.dart';
import '../models/calendar_view_mode.dart';
import '../models/user_account.dart';
import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import 'account_actions.dart';
import 'app_logo.dart';
import 'mini_month.dart';

/// Persistent dark sidebar that anchors navigation, date picking and filters.
class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.onNewEvent,
    required this.onPlanFocus,
    required this.onOpenSettings,
    required this.onConnectCalendar,
    required this.onOpenDashboard,
    required this.dashboardActive,
    required this.onSelectMode,
    this.onClose,
  });

  final VoidCallback onNewEvent;
  final VoidCallback onPlanFocus;
  final VoidCallback onOpenSettings;
  final VoidCallback onConnectCalendar;
  final VoidCallback onOpenDashboard;
  final bool dashboardActive;
  final ValueChanged<CalendarViewMode> onSelectMode;

  /// Supplied when the sidebar lives inside a modal drawer.
  final VoidCallback? onClose;

  void _afterClose(VoidCallback callback) {
    if (onClose == null) {
      callback();
      return;
    }
    onClose!();
    Future<void>.delayed(const Duration(milliseconds: 220), callback);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CalendarController>();
    final user = context.watch<AuthController>().currentUser;
    final hiddenCount = controller.hiddenCategoryIds.length;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Brand.sidebarTop, Brand.sidebar],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
              child: Row(
                children: [
                  const BrandMark(size: 38, radius: 12),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BrandWordmark(
                          fontSize: 18.5,
                          accentColor: Brand.sidebarAccent,
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Plan beautifully.',
                          style: TextStyle(
                            color: Brand.sidebarMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onClose != null)
                    _SidebarIconButton(
                      icon: Icons.close_rounded,
                      tooltip: 'Close menu',
                      onTap: onClose!,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _NewEventButton(onTap: () => _afterClose(onNewEvent)),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _SidebarFocusButton(
                key: const Key('sidebar-focus-button'),
                showShortcut: onClose == null,
                onTap: () => _afterClose(onPlanFocus),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(8, 4, 8, 8),
                      child: _SectionLabel('Workspace'),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _DashboardNavItem(
                        active: dashboardActive,
                        onTap: () {
                          onOpenDashboard();
                          onClose?.call();
                        },
                      ),
                    ),
                    for (final mode in CalendarViewMode.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: _NavItem(
                          mode: mode,
                          active:
                              !dashboardActive && controller.viewMode == mode,
                          showShortcut: onClose == null,
                          onTap: () {
                            onSelectMode(mode);
                            onClose?.call();
                          },
                        ),
                      ),
                    const SizedBox(height: 14),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Divider(color: Color(0x14FFFFFF), height: 1),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: MiniMonth(onDateSelected: onClose),
                    ),
                    const SizedBox(height: 16),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Divider(color: Color(0x14FFFFFF), height: 1),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 2, 6),
                      child: Row(
                        children: [
                          const Expanded(child: _SectionLabel('Calendars')),
                          _SidebarIconButton(
                            key: const Key('sidebar-add-connection'),
                            icon: Icons.add_link_rounded,
                            tooltip: 'Connect a calendar',
                            onTap: () => _afterClose(onConnectCalendar),
                          ),
                          const SizedBox(width: 2),
                          _SidebarIconButton(
                            icon: Icons.tune_rounded,
                            tooltip: 'Manage calendars',
                            onTap: () => _afterClose(onOpenSettings),
                          ),
                        ],
                      ),
                    ),
                    for (final category in controller.categories)
                      _CalendarFilterRow(
                        category: category,
                        visible: controller.isCategoryVisible(category.id),
                        count: controller.eventCountForCategory(category.id),
                        onTap: () => controller.toggleCategory(category.id),
                      ),
                    if (hiddenCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: controller.showAllCategories,
                            style: TextButton.styleFrom(
                              foregroundColor: Brand.sidebarAccent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 30),
                              textStyle: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: Text('Show all ($hiddenCount hidden)'),
                          ),
                        ),
                      ),
                    if (controller.connections.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(8, 0, 8, 6),
                        child: _SectionLabel('Connected'),
                      ),
                      for (final connection in controller.connections)
                        _ConnectionFilterRow(
                          connection: connection,
                          visible: connection.enabled,
                          count: controller.eventCountForConnection(
                            connection.id,
                          ),
                          onTap: () =>
                              controller.toggleConnection(connection.id),
                        ),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: _SidebarConnectButton(
                          key: const Key('sidebar-connect-calendar'),
                          onTap: () => _afterClose(onConnectCalendar),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Divider(color: Color(0x14FFFFFF), height: 1),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: _SettingsFooter(onTap: () => _afterClose(onOpenSettings)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: _AccountFooter(
                user: user,
                onSignOut: () => confirmSignOut(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountFooter extends StatelessWidget {
  const _AccountFooter({required this.user, required this.onSignOut});

  final UserAccount? user;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final name = user?.name ?? 'CalendarCraft';
    final email = user?.email ?? 'Signed out';
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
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
                letterSpacing: 0.2,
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
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Brand.sidebarText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Brand.sidebarMuted.withValues(alpha: 0.92),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Sign out',
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('sidebar-sign-out'),
                onTap: onSignOut,
                hoverColor: Colors.white.withValues(alpha: 0.08),
                child: const SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(
                    Icons.logout_rounded,
                    size: 17,
                    color: Brand.sidebarMuted,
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

class _NewEventButton extends StatelessWidget {
  const _NewEventButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Brand.indigo.withValues(alpha: 0.38),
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
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          child: InkWell(
            onTap: onTap,
            splashColor: Colors.white.withValues(alpha: 0.14),
            highlightColor: Colors.white.withValues(alpha: 0.06),
            child: SizedBox(
              height: 46,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'New event',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                    Container(
                      width: 24,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        'N',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarFocusButton extends StatelessWidget {
  const _SidebarFocusButton({
    super.key,
    required this.showShortcut,
    required this.onTap,
  });

  final bool showShortcut;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(13);
    return Material(
      color: Colors.white.withValues(alpha: 0.055),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.08),
        splashColor: Colors.white.withValues(alpha: 0.08),
        child: SizedBox(
          height: 42,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              children: [
                const Icon(
                  Icons.center_focus_strong_outlined,
                  size: 18,
                  color: Brand.sidebarAccent,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Auto-schedule focus',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Brand.sidebarText.withValues(alpha: 0.92),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.05,
                    ),
                  ),
                ),
                if (showShortcut)
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.055),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'P',
                      style: TextStyle(
                        color: Brand.sidebarMuted.withValues(alpha: 0.72),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        color: Brand.sidebarMuted.withValues(alpha: 0.82),
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.5,
        height: 1.2,
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.mode,
    required this.active,
    required this.showShortcut,
    required this.onTap,
  });

  final CalendarViewMode mode;
  final bool active;
  final bool showShortcut;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: active ? Colors.white.withValues(alpha: 0.10) : Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.06),
        splashColor: Colors.white.withValues(alpha: 0.08),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: active
                ? Border.all(color: Colors.white.withValues(alpha: 0.06))
                : null,
          ),
          child: Row(
            children: [
              Icon(
                mode.icon,
                size: 19,
                color: active ? Brand.sidebarAccent : Brand.sidebarMuted,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  mode.label,
                  style: TextStyle(
                    color: active
                        ? Brand.sidebarText
                        : Brand.sidebarMuted.withValues(alpha: 0.94),
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: -0.05,
                  ),
                ),
              ),
              if (active)
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Brand.sidebarAccent,
                    shape: BoxShape.circle,
                  ),
                )
              else if (showShortcut)
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.045),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    mode.shortcutHint,
                    style: TextStyle(
                      color: Brand.sidebarMuted.withValues(alpha: 0.65),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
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

class _DashboardNavItem extends StatelessWidget {
  const _DashboardNavItem({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: active ? Colors.white.withValues(alpha: 0.10) : Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.06),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: active
                ? Border.all(color: Colors.white.withValues(alpha: 0.06))
                : null,
          ),
          child: Row(
            children: [
              Icon(
                Icons.dashboard_outlined,
                size: 19,
                color: active ? Brand.sidebarAccent : Brand.sidebarMuted,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  'Calendar dashboard',
                  style: TextStyle(
                    color: active
                        ? Brand.sidebarText
                        : Brand.sidebarMuted.withValues(alpha: 0.94),
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              if (active)
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Brand.sidebarAccent,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarFilterRow extends StatelessWidget {
  const _CalendarFilterRow({
    required this.category,
    required this.visible,
    required this.count,
    required this.onTap,
  });

  final CalendarCategory category;
  final bool visible;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final displayColor = Color.lerp(category.color, Colors.white, 0.16)!;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: visible ? displayColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: visible
                        ? displayColor
                        : displayColor.withValues(alpha: 0.65),
                    width: 1.4,
                  ),
                ),
                child: visible
                    ? const Icon(
                        Icons.check_rounded,
                        size: 13,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: visible
                        ? Brand.sidebarText.withValues(alpha: 0.94)
                        : Brand.sidebarMuted.withValues(alpha: 0.68),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  color: Brand.sidebarMuted.withValues(alpha: 0.65),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsFooter extends StatelessWidget {
  const _SettingsFooter({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: Brand.sidebarText,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Settings & appearance',
                      style: TextStyle(
                        color: Brand.sidebarText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 2),
                    Row(
                      children: [
                        _OnlineDot(),
                        SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Saved offline on this device',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Brand.sidebarMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: Brand.sidebarMuted.withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnlineDot extends StatelessWidget {
  const _OnlineDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        color: Color(0xFF4ADE80),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _ConnectionFilterRow extends StatelessWidget {
  const _ConnectionFilterRow({
    required this.connection,
    required this.visible,
    required this.count,
    required this.onTap,
  });

  final CalendarConnection connection;
  final bool visible;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final displayColor = Color.lerp(connection.color, Colors.white, 0.2)!;
    return Tooltip(
      message: '${connection.provider.label} · ${connection.account}',
      waitDuration: const Duration(milliseconds: 600),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.white.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: visible ? displayColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: visible
                          ? displayColor
                          : displayColor.withValues(alpha: 0.65),
                      width: 1.4,
                    ),
                  ),
                  child: visible
                      ? const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 9),
                Icon(
                  connection.provider.icon,
                  size: 14,
                  color: displayColor.withValues(alpha: visible ? 1 : 0.65),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    connection.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: visible
                          ? Brand.sidebarText.withValues(alpha: 0.94)
                          : Brand.sidebarMuted.withValues(alpha: 0.68),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    color: Brand.sidebarMuted.withValues(alpha: 0.65),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

class _SidebarConnectButton extends StatelessWidget {
  const _SidebarConnectButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: Colors.white.withValues(alpha: 0.045),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.06),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.add_link_rounded,
                size: 16,
                color: Brand.sidebarAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Connect calendar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Brand.sidebarText.withValues(alpha: 0.9),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: Brand.sidebarMuted.withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarIconButton extends StatelessWidget {
  const _SidebarIconButton({
    super.key,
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
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.white.withValues(alpha: 0.08),
          child: SizedBox(
            width: 30,
            height: 30,
            child: Icon(icon, size: 17, color: Brand.sidebarMuted),
          ),
        ),
      ),
    );
  }
}
