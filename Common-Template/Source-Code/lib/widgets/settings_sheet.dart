import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_category.dart';
import '../models/calendar_connection.dart';
import '../models/focus_time.dart';
import '../models/meeting_slot.dart';
import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'account_actions.dart';
import 'calendar_connections.dart';

/// Opens settings as a full-height sheet on phones and a spacious dialog on
/// larger screens.
Future<void> showSettingsSheet(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final isPhone = size.width < 640;

  if (isPhone) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      elevation: 0,
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        return AnimatedPadding(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: Padding(
            padding: EdgeInsets.only(top: media.padding.top + 30),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: const _SettingsPanel(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                showBorder: false,
              ),
            ),
          ),
        );
      },
    );
  }

  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (dialogContext) {
      final media = MediaQuery.of(dialogContext);
      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 590,
            maxHeight: media.size.height - 64,
          ),
          child: const _SettingsPanel(
            borderRadius: BorderRadius.all(Radius.circular(26)),
            showBorder: true,
          ),
        ),
      );
    },
  );
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({required this.borderRadius, required this.showBorder});

  static const List<int> _startHours = <int>[
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
    16,
    17,
    18,
    19,
    20,
    21,
  ];
  static const List<int> _endHours = <int>[
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
    16,
    17,
    18,
    19,
    20,
    21,
    22,
    23,
  ];

  final BorderRadius borderRadius;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final user = context.watch<AuthController>().currentUser;
    final isPhone = MediaQuery.sizeOf(context).width < 640;
    final horizontal = isPhone ? 18.0 : 24.0;
    final maxHeight = isPhone
        ? MediaQuery.sizeOf(context).height -
              MediaQuery.paddingOf(context).top -
              30
        : MediaQuery.sizeOf(context).height - 64;

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: showBorder ? BorderSide(color: colors.border) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontal,
                isPhone ? 18 : 20,
                14,
                12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Settings',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            height: 1.2,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Make CalendarCraft feel like yours',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _PanelCloseButton(onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Divider(height: 1, color: colors.border),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsCard(
                      icon: Icons.person_outline_rounded,
                      title: 'Account',
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                gradient: Brand.avatarGradient,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                accountInitials(user),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    user?.name ?? 'CalendarCraft user',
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
                                    user?.email ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              key: const Key('settings-sign-out'),
                              onPressed: () =>
                                  confirmSignOut(context, closeRoute: true),
                              icon: const Icon(Icons.logout_rounded, size: 16),
                              label: const Text('Sign out'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.danger,
                                side: BorderSide(
                                  color: colors.danger.withValues(alpha: 0.32),
                                ),
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 8,
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Signed in on this device. Signing out keeps your events and preferences saved here.',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _SettingsCard(
                      icon: Icons.cloud_sync_outlined,
                      title: 'Connected calendars',
                      trailing: controller.connections.isEmpty
                          ? null
                          : TextButton.icon(
                              key: const Key('connect-calendar-button'),
                              onPressed: () =>
                                  showConnectCalendarDialog(context),
                              icon: const Icon(
                                Icons.add_link_rounded,
                                size: 17,
                              ),
                              label: const Text('Add calendar'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                            ),
                      children: [
                        if (controller.connections.isEmpty)
                          _ConnectionsEmptyState(
                            onConnect: () => showConnectCalendarDialog(context),
                          )
                        else ...[
                          Text(
                            '${controller.connections.length} calendar${controller.connections.length == 1 ? '' : 's'} connected. Toggle one off to hide its events without disconnecting.',
                            style: TextStyle(
                              fontSize: 11.8,
                              height: 1.4,
                              fontWeight: FontWeight.w500,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (
                            var i = 0;
                            i < controller.connections.length;
                            i++
                          ) ...[
                            if (i > 0) const _CardDivider(),
                            _ConnectionRow(
                              connection: controller.connections[i],
                              eventCount: controller.eventCountForConnection(
                                controller.connections[i].id,
                              ),
                              onToggle: () => controller.toggleConnection(
                                controller.connections[i].id,
                              ),
                              onSync: () => controller.syncConnection(
                                controller.connections[i].id,
                              ),
                              onDisconnect: () => confirmDisconnectCalendar(
                                context,
                                controller.connections[i],
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _SettingsCard(
                      icon: Icons.palette_outlined,
                      title: 'Appearance',
                      children: [
                        _SettingBlock(
                          title: 'Theme',
                          subtitle: 'Follow your system or pick a side.',
                          child: _ChoiceSegmented<ThemeMode>(
                            value: controller.themeMode,
                            options: const [
                              _ChoiceOption(
                                value: ThemeMode.system,
                                label: 'System',
                                icon: Icons.brightness_auto_outlined,
                              ),
                              _ChoiceOption(
                                value: ThemeMode.light,
                                label: 'Light',
                                icon: Icons.light_mode_outlined,
                              ),
                              _ChoiceOption(
                                value: ThemeMode.dark,
                                label: 'Dark',
                                icon: Icons.dark_mode_outlined,
                              ),
                            ],
                            onChanged: controller.setThemeMode,
                          ),
                        ),
                        const _CardDivider(),
                        _SettingBlock(
                          title: 'Week starts on',
                          subtitle: 'Controls month grids and week ranges.',
                          child: _ChoiceSegmented<int>(
                            value: controller.weekStartsOn,
                            options: const [
                              _ChoiceOption(
                                value: DateTime.sunday,
                                label: 'Sunday',
                              ),
                              _ChoiceOption(
                                value: DateTime.monday,
                                label: 'Monday',
                              ),
                            ],
                            onChanged: controller.setWeekStartsOn,
                          ),
                        ),
                        const _CardDivider(),
                        _SettingBlock(
                          title: 'Time format',
                          subtitle: 'Applies to events, pickers and timelines.',
                          child: _ChoiceSegmented<bool>(
                            value: controller.use24Hour,
                            options: const [
                              _ChoiceOption(value: false, label: '12-hour'),
                              _ChoiceOption(value: true, label: '24-hour'),
                            ],
                            onChanged: controller.setUse24Hour,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _buildFocusPreferencesCard(context, controller),
                    const SizedBox(height: 14),
                    _buildMeetingPreferencesCard(context, controller),
                    const SizedBox(height: 14),
                    _SettingsCard(
                      icon: Icons.layers_outlined,
                      title: 'Calendars',
                      trailing: TextButton.icon(
                        onPressed: () =>
                            _openCategoryEditor(context, controller),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Add'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                      children: [
                        if (controller.categories.isEmpty)
                          Text(
                            'No calendars yet.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: colors.textSecondary,
                            ),
                          )
                        else
                          for (
                            var i = 0;
                            i < controller.categories.length;
                            i++
                          ) ...[
                            if (i > 0) const _CardDivider(),
                            _CategoryRow(
                              category: controller.categories[i],
                              eventCount: controller.eventCountForCategory(
                                controller.categories[i].id,
                              ),
                              onEdit: () => _openCategoryEditor(
                                context,
                                controller,
                                category: controller.categories[i],
                              ),
                            ),
                          ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _SettingsCard(
                      icon: Icons.shield_outlined,
                      title: 'Data & storage',
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.cloud_off_outlined,
                                size: 18,
                                color: colors.success,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Offline-first, always yours',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Events, connected calendars and preferences are saved locally on this device alongside your CalendarCraft account. No cloud, no clutter, no noise.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.45,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () => _confirmReset(context, controller),
                            icon: const Icon(
                              Icons.restart_alt_rounded,
                              size: 18,
                            ),
                            label: const Text('Reset demo data'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              side: BorderSide(color: colors.borderStrong),
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Text(
                        'CalendarCraft 1.0.0  ·  Crafted for calmer days',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFocusPreferencesCard(
    BuildContext context,
    CalendarController controller,
  ) {
    final colors = context.colors;
    final prefs = controller.focusPreferences;
    final isDefault = prefs == const FocusPreferences();
    void update(FocusPreferences next) {
      controller.setFocusPreferences(fitFocusWindow(next));
    }

    return _SettingsCard(
      icon: Icons.center_focus_strong_outlined,
      title: 'Focus time',
      trailing: isDefault
          ? null
          : TextButton(
              key: const Key('settings-focus-reset'),
              onPressed: () =>
                  controller.setFocusPreferences(const FocusPreferences()),
              style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Reset'),
            ),
      children: [
        Text(
          'Auto-schedule finds clear runs and protects them as focus blocks in your Focus calendar. Changes save automatically.',
          style: TextStyle(
            fontSize: 11.8,
            height: 1.45,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        _SettingBlock(
          title: 'Block length',
          subtitle: 'How long each deep-work block should be.',
          child: _ChoiceSegmented<int>(
            keyPrefix: 'settings-focus-minutes',
            value: prefs.blockMinutes,
            options: [
              for (final minutes in focusBlockDurationOptions)
                _ChoiceOption(
                  value: minutes,
                  label: focusBlockLengthLabel(minutes),
                ),
            ],
            onChanged: (value) {
              update(prefs.copyWith(blockMinutes: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Blocks per week',
          subtitle: 'Goal for the next seven days.',
          child: _ChoiceSegmented<int>(
            keyPrefix: 'settings-focus-blocks',
            value: prefs.blocksPerWeek,
            options: [
              for (final blocks in focusBlocksPerWeekOptions)
                _ChoiceOption(value: blocks, label: '$blocks blocks'),
            ],
            onChanged: (value) {
              update(prefs.copyWith(blocksPerWeek: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Preferred hours',
          subtitle: 'Only place blocks inside this window.',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 102,
                child: _MeetingHourDropdown(
                  key: const Key('settings-focus-start-hour'),
                  value: prefs.dayStartHour,
                  hours: _startHours,
                  optionKeyPrefix: 'settings-focus-start-hour-option',
                  tooltip: 'Earliest focus hour',
                  use24Hour: controller.use24Hour,
                  onChanged: (hour) {
                    update(
                      prefs.copyWith(
                        dayStartHour: hour,
                        dayEndHour: hour >= prefs.dayEndHour
                            ? hour + 1
                            : prefs.dayEndHour,
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Text(
                  'to',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textTertiary,
                  ),
                ),
              ),
              SizedBox(
                width: 102,
                child: _MeetingHourDropdown(
                  key: const Key('settings-focus-end-hour'),
                  value: prefs.dayEndHour,
                  hours: _endHours,
                  optionKeyPrefix: 'settings-focus-end-hour-option',
                  tooltip: 'Latest focus end hour',
                  use24Hour: controller.use24Hour,
                  onChanged: (hour) {
                    update(
                      prefs.copyWith(
                        dayStartHour: hour <= prefs.dayStartHour
                            ? hour - 1
                            : prefs.dayStartHour,
                        dayEndHour: hour,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Best time to focus',
          subtitle: 'Nudge blocks toward when you do deep work.',
          child: _ChoiceSegmented<MeetingTimeOfDay>(
            keyPrefix: 'settings-focus-time-of-day',
            keyFor: (value) => value.name,
            value: prefs.timeOfDay,
            options: [
              for (final time in MeetingTimeOfDay.values)
                _ChoiceOption(value: time, label: time.label),
            ],
            onChanged: (value) {
              update(prefs.copyWith(timeOfDay: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Buffer around events',
          subtitle: 'Keep a little breathing room when protecting time.',
          child: _ChoiceSegmented<int>(
            keyPrefix: 'settings-focus-buffer',
            value: prefs.bufferMinutes,
            options: [
              for (final minutes in focusBufferOptions)
                _ChoiceOption(
                  value: minutes,
                  label: minutes == 0 ? 'None' : '$minutes min',
                ),
            ],
            onChanged: (value) {
              update(prefs.copyWith(bufferMinutes: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Weekdays only',
          subtitle: 'Keep automatic focus blocks off the weekend.',
          child: Switch.adaptive(
            key: const Key('settings-focus-weekdays-only'),
            value: prefs.weekdaysOnly,
            onChanged: (value) {
              update(prefs.copyWith(weekdaysOnly: value));
            },
            activeThumbColor: Colors.white,
            activeTrackColor: colors.primary,
            inactiveThumbColor: colors.surface,
            inactiveTrackColor: colors.borderStrong,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
    );
  }

  Widget _buildMeetingPreferencesCard(
    BuildContext context,
    CalendarController controller,
  ) {
    final colors = context.colors;
    final prefs = controller.meetingPreferences;
    final isDefault = prefs == const MeetingPreferences();
    void update(MeetingPreferences next) {
      controller.setMeetingPreferences(next);
    }

    return _SettingsCard(
      icon: Icons.auto_awesome_outlined,
      title: 'Meeting preferences',
      trailing: isDefault
          ? null
          : TextButton(
              key: const Key('settings-meeting-reset'),
              onPressed: () =>
                  controller.setMeetingPreferences(const MeetingPreferences()),
              style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Reset'),
            ),
      children: [
        Text(
          'Find a time uses these to filter slots and rank suggestions. Changes save automatically.',
          style: TextStyle(
            fontSize: 11.8,
            height: 1.45,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        _SettingBlock(
          title: 'Default length',
          subtitle: 'Starting point for a new time search.',
          child: _ChoiceSegmented<int>(
            keyPrefix: 'settings-meeting-duration',
            value: prefs.durationMinutes,
            options: [
              for (final minutes in meetingDurationOptions)
                _ChoiceOption(
                  value: minutes,
                  label: _meetingLengthLabel(minutes),
                ),
            ],
            onChanged: (value) {
              update(prefs.copyWith(durationMinutes: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Search window',
          subtitle: 'How far ahead to look for clear times.',
          child: _ChoiceSegmented<int>(
            keyPrefix: 'settings-meeting-window',
            value: prefs.daysAhead,
            options: [
              for (final days in meetingSearchWindowOptions)
                _ChoiceOption(value: days, label: '$days days'),
            ],
            onChanged: (value) {
              update(prefs.copyWith(daysAhead: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Preferred hours',
          subtitle: 'Keep suggestions inside your working day.',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 102,
                child: _MeetingHourDropdown(
                  key: const Key('settings-meeting-start-hour'),
                  value: prefs.dayStartHour,
                  hours: _startHours,
                  optionKeyPrefix: 'settings-meeting-start-hour-option',
                  tooltip: 'Earliest start hour',
                  use24Hour: controller.use24Hour,
                  onChanged: (hour) {
                    update(
                      prefs.copyWith(
                        dayStartHour: hour,
                        dayEndHour: hour >= prefs.dayEndHour
                            ? hour + 1
                            : prefs.dayEndHour,
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Text(
                  'to',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textTertiary,
                  ),
                ),
              ),
              SizedBox(
                width: 102,
                child: _MeetingHourDropdown(
                  key: const Key('settings-meeting-end-hour'),
                  value: prefs.dayEndHour,
                  hours: _endHours,
                  optionKeyPrefix: 'settings-meeting-end-hour-option',
                  tooltip: 'Latest end hour',
                  use24Hour: controller.use24Hour,
                  onChanged: (hour) {
                    update(
                      prefs.copyWith(
                        dayStartHour: hour <= prefs.dayStartHour
                            ? hour - 1
                            : prefs.dayStartHour,
                        dayEndHour: hour,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Time of day',
          subtitle: 'Nudge suggestions toward when you focus best.',
          child: _ChoiceSegmented<MeetingTimeOfDay>(
            keyPrefix: 'settings-meeting-time-of-day',
            keyFor: (value) => value.name,
            value: prefs.timeOfDay,
            options: [
              for (final time in MeetingTimeOfDay.values)
                _ChoiceOption(value: time, label: time.label),
            ],
            onChanged: (value) {
              update(prefs.copyWith(timeOfDay: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Buffer between meetings',
          subtitle: 'Keep breathing room around back-to-backs.',
          child: _ChoiceSegmented<int>(
            keyPrefix: 'settings-meeting-buffer',
            value: prefs.bufferMinutes,
            options: [
              for (final minutes in meetingBufferOptions)
                _ChoiceOption(
                  value: minutes,
                  label: minutes == 0 ? 'None' : '$minutes min',
                ),
            ],
            onChanged: (value) {
              update(prefs.copyWith(bufferMinutes: value));
            },
          ),
        ),
        const _CardDivider(),
        _SettingBlock(
          title: 'Weekdays only',
          subtitle: 'Skip Saturday and Sunday when suggesting times.',
          child: Switch.adaptive(
            key: const Key('settings-meeting-weekdays-only'),
            value: prefs.weekdaysOnly,
            onChanged: (value) {
              update(prefs.copyWith(weekdaysOnly: value));
            },
            activeThumbColor: Colors.white,
            activeTrackColor: colors.primary,
            inactiveThumbColor: colors.surface,
            inactiveTrackColor: colors.borderStrong,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
    );
  }
}

String _meetingLengthLabel(int minutes) {
  if (minutes == 60) return '1 hour';
  return '$minutes min';
}

Future<void> _openCategoryEditor(
  BuildContext context,
  CalendarController controller, {
  CalendarCategory? category,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (dialogContext) =>
        _CategoryEditorDialog(controller: controller, category: category),
  );
}

Future<void> _confirmReset(
  BuildContext context,
  CalendarController controller,
) async {
  final colors = context.colors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.surface,
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      title: Text(
        'Reset demo data?',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: colors.textPrimary,
        ),
      ),
      content: Text(
        'This replaces your current events, calendars and connected calendars with the sample week and returns to today. Your theme, week start, time format, focus preferences and meeting preferences stay as they are.',
        style: TextStyle(
          fontSize: 13.5,
          height: 1.5,
          fontWeight: FontWeight.w500,
          color: colors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.danger,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 40),
          ),
          child: const Text('Reset data'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  controller.resetDemoData();
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Demo data restored'),
      duration: Duration(seconds: 2),
    ),
  );
}

class _ConnectionsEmptyState extends StatelessWidget {
  const _ConnectionsEmptyState({required this.onConnect});

  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final provider in CalendarProvider.values)
                ConnectionBadge(
                  provider: provider,
                  colorValue: provider.defaultColorValue,
                  size: 30,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Every schedule, one calm view',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.1,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Connect Google Calendar, Microsoft Outlook, Apple iCloud or an ICS feed. Add as many accounts as you like — each one gets its own colour and visibility toggle.',
            style: TextStyle(
              fontSize: 11.8,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('connect-calendar-button'),
            onPressed: onConnect,
            icon: const Icon(Icons.add_link_rounded, size: 17),
            label: const Text('Connect a calendar'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionRow extends StatelessWidget {
  const _ConnectionRow({
    required this.connection,
    required this.eventCount,
    required this.onToggle,
    required this.onSync,
    required this.onDisconnect,
  });

  final CalendarConnection connection;
  final int eventCount;
  final VoidCallback onToggle;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final now = context.read<CalendarController>().now();
    final status = connectionStatusLabel(
      connection: connection,
      now: now,
      eventCount: eventCount,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConnectionBadge(
              provider: connection.provider,
              colorValue: connection.colorValue,
              size: 38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    connection.name,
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
                    connection.account,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: connection.enabled
                              ? colors.success
                              : colors.textTertiary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: connection.enabled
                                ? colors.textSecondary
                                : colors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Tooltip(
              message: connection.enabled
                  ? 'Hide events from ${connection.name}'
                  : 'Show events from ${connection.name}',
              child: Switch.adaptive(
                key: Key('connection-switch-${connection.id}'),
                value: connection.enabled,
                onChanged: (_) => onToggle(),
                activeThumbColor: Colors.white,
                activeTrackColor: colors.primary,
                inactiveThumbColor: colors.surface,
                inactiveTrackColor: colors.borderStrong,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 2,
          runSpacing: 2,
          children: [
            TextButton.icon(
              key: Key('connection-sync-${connection.id}'),
              onPressed: onSync,
              icon: const Icon(Icons.sync_rounded, size: 15),
              label: const Text('Sync now'),
              style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton.icon(
              key: Key('connection-disconnect-${connection.id}'),
              onPressed: onDisconnect,
              icon: const Icon(Icons.link_off_rounded, size: 15),
              label: const Text('Disconnect'),
              style: TextButton.styleFrom(
                foregroundColor: colors.danger,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: colors.surfaceMuted.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: colors.primary),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.15,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _CardDivider extends StatelessWidget {
  const _CardDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Divider(height: 1, color: context.colors.border),
    );
  }
}

class _SettingBlock extends StatelessWidget {
  const _SettingBlock({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 430) {
          return Row(
            children: [
              Expanded(child: label),
              const SizedBox(width: 16),
              // Keep the label readable even when a control has many options;
              // wider controls wrap onto another line instead of squeezing it.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.62,
                ),
                child: child,
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label,
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: child),
          ],
        );
      },
    );
  }
}

class _ChoiceOption<T> {
  const _ChoiceOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

class _ChoiceSegmented<T> extends StatelessWidget {
  const _ChoiceSegmented({
    required this.value,
    required this.options,
    required this.onChanged,
    this.keyPrefix,
    this.keyFor,
  });

  final T value;
  final List<_ChoiceOption<T>> options;
  final ValueChanged<T> onChanged;
  final String? keyPrefix;
  final String Function(T value)? keyFor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      // Wrap keeps every option reachable on narrow phones or with large text
      // instead of overflowing the panel horizontally.
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final option in options)
            _ChoiceItem<T>(
              key: keyPrefix == null
                  ? null
                  : Key(
                      '$keyPrefix-${keyFor?.call(option.value) ?? option.value}',
                    ),
              option: option,
              selected: option.value == value,
              onTap: () => onChanged(option.value),
            ),
        ],
      ),
    );
  }
}

class _ChoiceItem<T> extends StatelessWidget {
  const _ChoiceItem({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _ChoiceOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(9);
    return Material(
      color: selected ? colors.primary : Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: selected ? null : onTap,
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (option.icon != null) ...[
                  Icon(
                    option.icon,
                    size: 14.5,
                    color: selected ? Colors.white : colors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  option.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : colors.textSecondary,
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

class _MeetingHourDropdown extends StatelessWidget {
  const _MeetingHourDropdown({
    super.key,
    required this.value,
    required this.hours,
    required this.optionKeyPrefix,
    required this.tooltip,
    required this.use24Hour,
    required this.onChanged,
  });

  final int value;
  final List<int> hours;
  final String optionKeyPrefix;
  final String tooltip;
  final bool use24Hour;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopupMenuButton<int>(
      tooltip: tooltip,
      position: PopupMenuPosition.under,
      padding: EdgeInsets.zero,
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      onSelected: onChanged,
      itemBuilder: (menuContext) => [
        for (final hour in hours)
          PopupMenuItem<int>(
            key: Key('$optionKeyPrefix-$hour'),
            value: hour,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  hour == value
                      ? Icons.check_circle_rounded
                      : Icons.schedule_outlined,
                  size: 15,
                  color: hour == value ? colors.primary : colors.textTertiary,
                ),
                const SizedBox(width: 8),
                Text(
                  formatHourLabel(hour, use24Hour: use24Hour),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: hour == value
                        ? FontWeight.w700
                        : FontWeight.w600,
                    color: hour == value ? colors.primary : colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, size: 14, color: colors.textSecondary),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                formatHourLabel(value, use24Hour: use24Hour),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Icon(
              Icons.expand_more_rounded,
              size: 16,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.eventCount,
    required this.onEdit,
  });

  final CalendarCategory category;
  final int eventCount;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = context.categoryForeground(category.color);
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: category.color.withValues(
              alpha: context.isDark ? 0.24 : 0.14,
            ),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(category.icon, size: 18, color: fg),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                category.name,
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
                '$eventCount event${eventCount == 1 ? '' : 's'}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onEdit,
          tooltip: 'Edit ${category.name}',
          icon: const Icon(Icons.edit_outlined, size: 18),
          style: IconButton.styleFrom(
            minimumSize: const Size(36, 36),
            maximumSize: const Size(36, 36),
            padding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }
}

class _PanelCloseButton extends StatelessWidget {
  const _PanelCloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: 'Close',
      child: Material(
        color: colors.surfaceMuted,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              Icons.close_rounded,
              size: 18,
              color: colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryEditorDialog extends StatefulWidget {
  const _CategoryEditorDialog({required this.controller, this.category});

  final CalendarController controller;
  final CalendarCategory? category;

  @override
  State<_CategoryEditorDialog> createState() => _CategoryEditorDialogState();
}

class _CategoryEditorDialogState extends State<_CategoryEditorDialog> {
  late final TextEditingController _nameController;
  late int _colorValue;
  String? _error;

  bool get _isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    final category = widget.category;
    _nameController = TextEditingController(text: category?.name ?? '');
    if (category != null) {
      _colorValue = category.colorValue;
    } else {
      final used = widget.controller.categories
          .map((item) => item.colorValue)
          .toSet();
      _colorValue = CalendarCategory.presetColors.firstWhere(
        (color) => !used.contains(color),
        orElse: () =>
            CalendarCategory.presetColors[widget.controller.categories.length %
                CalendarCategory.presetColors.length],
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give this calendar a name.');
      return;
    }
    if (widget.controller.isCategoryNameTaken(
      name,
      exceptId: widget.category?.id,
    )) {
      setState(() => _error = 'A calendar with that name already exists.');
      return;
    }

    final success = _isEditing
        ? widget.controller.updateCategory(
            widget.category!.id,
            name: name,
            colorValue: _colorValue,
          )
        : widget.controller.addCategory(name: name, colorValue: _colorValue);
    if (!success) {
      setState(() => _error = 'That name cannot be used. Try another one.');
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final category = widget.category;
    if (category == null) return;
    final colors = context.colors;
    final fallback = widget.controller.categories.firstWhere(
      (item) => item.id != category.id,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.surface,
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        title: Text(
          'Delete “${category.name}”?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: colors.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        content: Text(
          'Its ${widget.controller.eventCountForCategory(category.id)} event${widget.controller.eventCountForCategory(category.id) == 1 ? '' : 's'} will move to “${fallback.name}”. This cannot be undone.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 40),
            ),
            child: const Text('Delete calendar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    widget.controller.deleteCategory(category.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final previewColor = Color(_colorValue);
    final canDelete = _isEditing && widget.controller.categories.length > 1;
    final radius = BorderRadius.circular(24);

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: previewColor.withValues(
                          alpha: context.isDark ? 0.25 : 0.15,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        _isEditing
                            ? widget.category!.icon
                            : Icons.sell_outlined,
                        size: 19,
                        color: context.categoryForeground(previewColor),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        _isEditing ? 'Edit calendar' : 'New calendar',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.25,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    _PanelCloseButton(onTap: () => Navigator.of(context).pop()),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'NAME',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 7),
                TextField(
                  controller: _nameController,
                  autofocus: true,
                  maxLength: 24,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'e.g. Side project',
                    counterText: '',
                    prefixIcon: const Icon(Icons.sell_outlined, size: 18),
                    errorText: _error,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'COLOR',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final value in CalendarCategory.presetColors)
                      _ColorChoice(
                        value: value,
                        selected: value == _colorValue,
                        onTap: () => setState(() => _colorValue = value),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    if (canDelete)
                      TextButton.icon(
                        onPressed: _delete,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                        ),
                        label: const Text('Delete'),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.danger,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    const Spacer(),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 17),
                      ),
                      child: Text(_isEditing ? 'Save' : 'Create'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = Color(value);
    return Tooltip(
      message: 'Choose colour',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 38,
          height: 38,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? colors.textPrimary : Colors.transparent,
              width: 1.8,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: selected
                ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                : null,
          ),
        ),
      ),
    );
  }
}
