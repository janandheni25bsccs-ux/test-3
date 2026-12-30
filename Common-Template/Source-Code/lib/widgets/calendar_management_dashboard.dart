import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../models/calendar_connection.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import 'mobile_month.dart';
import 'month_view.dart';

/// A management page that displays every local and connected calendar.
class CalendarManagementDashboard extends StatelessWidget {
  const CalendarManagementDashboard({
    super.key,
    required this.onConnectCalendar,
    required this.onManageSettings,
    required this.onShowDay,
    required this.onAddEvent,
    required this.onEditEvent,
  });

  final VoidCallback onConnectCalendar;
  final VoidCallback onManageSettings;
  final ValueChanged<DateTime> onShowDay;
  final ValueChanged<DateTime> onAddEvent;
  final ValueChanged<CalendarEvent> onEditEvent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 720;

    return SafeArea(
      top: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          compact ? 14 : 26,
          compact ? 14 : 18,
          compact ? 14 : 26,
          compact ? 96 : 32,
        ),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Calendar dashboard',
                      style: TextStyle(
                        fontFamily: 'InstrumentSerif',
                        fontSize: compact ? 32 : 42,
                        height: 1.02,
                        fontWeight: FontWeight.w400,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'See every calendar, control what appears, and connect another account.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 12),
                _OutlineButton(
                  icon: Icons.tune_rounded,
                  label: 'Manage',
                  onTap: onManageSettings,
                ),
                const SizedBox(width: 8),
                _PrimaryButton(
                  icon: Icons.add_link_rounded,
                  label: 'Connect calendar',
                  onTap: onConnectCalendar,
                ),
              ],
            ],
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _SummaryCard(
                icon: Icons.calendar_month_rounded,
                label: 'Calendars',
                value:
                    '${controller.categories.length + controller.connections.length}',
                detail:
                    '${controller.categories.length} local · ${controller.connections.length} connected',
              ),
              _SummaryCard(
                icon: Icons.event_available_rounded,
                label: 'Events',
                value: '${controller.events.length}',
                detail: 'Across all calendars',
              ),
              _SummaryCard(
                icon: Icons.visibility_outlined,
                label: 'Visible',
                value:
                    '${controller.categories.length - controller.hiddenCategoryIds.length + controller.connections.where((item) => item.enabled).length}',
                detail: 'Calendars currently shown',
              ),
            ],
          ),
          if (compact) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _OutlineButton(
                    icon: Icons.tune_rounded,
                    label: 'Manage',
                    onTap: onManageSettings,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PrimaryButton(
                    icon: Icons.add_link_rounded,
                    label: 'Connect',
                    onTap: onConnectCalendar,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 28),
          _SectionHeading(
            title: 'Monthly calendar',
            subtitle: 'A full month view across your visible calendars.',
          ),
          const SizedBox(height: 10),
          if (compact)
            MobileMonthView(
              onShowDay: onShowDay,
              onAddEvent: onAddEvent,
              onEditEvent: onEditEvent,
            )
          else
            MonthView(
              expanded: false,
              compact: false,
              onShowDay: onShowDay,
              onAddEvent: onAddEvent,
              onEditEvent: onEditEvent,
            ),
          const SizedBox(height: 28),
          _SectionHeading(
            title: 'Local calendars',
            subtitle: 'Your built-in calendars and event groups.',
          ),
          const SizedBox(height: 10),
          for (final category in controller.categories) ...[
            _CalendarRow(
              icon: category.icon,
              color: category.color,
              title: category.name,
              subtitle: 'Local calendar',
              count: controller.eventCountForCategory(category.id),
              enabled: controller.isCategoryVisible(category.id),
              onToggle: () => controller.toggleCategory(category.id),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 22),
          _SectionHeading(
            title: 'Connected calendars',
            subtitle: 'External accounts and feeds linked to CalendarCraft.',
          ),
          const SizedBox(height: 10),
          if (controller.connections.isEmpty)
            _EmptyConnections(onConnect: onConnectCalendar)
          else
            for (final connection in controller.connections) ...[
              _CalendarRow(
                icon: connection.provider.icon,
                color: connection.color,
                title: connection.name,
                subtitle: connection.account,
                count: controller.eventCountForConnection(connection.id),
                enabled: connection.enabled,
                onToggle: () => controller.toggleConnection(connection.id),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: colors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _CalendarRow extends StatelessWidget {
  const _CalendarRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.enabled,
    required this.onToggle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final int count;
  final bool enabled;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                color.withValues(alpha: context.isDark ? 0.20 : 0.12),
                colors.surface,
              ),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: colors.surfaceMuted,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count event${count == 1 ? '' : 's'}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: enabled,
            onChanged: (_) => onToggle(),
            activeThumbColor: colors.primary,
          ),
        ],
      ),
    );
  }
}

class _EmptyConnections extends StatelessWidget {
  const _EmptyConnections({required this.onConnect});

  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Icon(Icons.add_link_rounded, size: 28, color: colors.primary),
          const SizedBox(height: 10),
          Text(
            'No calendars connected yet',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Connect Google, Outlook, iCloud, or an ICS feed.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          _PrimaryButton(
            icon: Icons.add_link_rounded,
            label: 'Connect calendar',
            onTap: onConnect,
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        foregroundColor: colors.textPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
