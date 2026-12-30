import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/focus_time.dart';
import '../models/meeting_slot.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'empty_state.dart';

/// Opens the automatic focus-time scheduler. Applying schedules the selected
/// focus blocks as local events in the Focus calendar and offers an undo.
Future<void> showFocusScheduleDialog(BuildContext context) async {
  final selected = await showDialog<List<FocusBlockSuggestion>>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (_) => const FocusScheduleDialog(),
  );
  if (!context.mounted || selected == null || selected.isEmpty) return;

  final controller = context.read<CalendarController>();
  final added = controller.applyFocusBlocks(selected);
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  if (added.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'No focus blocks added — those times are no longer free.',
        ),
        duration: Duration(seconds: 4),
      ),
    );
    return;
  }
  final label = added.length == 1
      ? '1 focus block added to Focus'
      : '${added.length} focus blocks added to Focus';
  messenger.showSnackBar(
    SnackBar(
      key: const Key('focus-added-snackbar'),
      content: Text(label),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          for (final event in added) {
            controller.deleteEvent(event.id);
          }
        },
      ),
    ),
  );
}

/// Responsive "Auto-schedule focus" dialog. The left side adjusts the shape
/// of the focus week; the right side previews the clear blocks that fit and
/// lets each one be included or left out before adding them to the calendar.
class FocusScheduleDialog extends StatefulWidget {
  const FocusScheduleDialog({super.key});

  @override
  State<FocusScheduleDialog> createState() => _FocusScheduleDialogState();
}

class _FocusScheduleDialogState extends State<FocusScheduleDialog> {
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

  int _blockMinutes = FocusPreferences.defaults.blockMinutes;
  int _blocksPerWeek = FocusPreferences.defaults.blocksPerWeek;
  int _startHour = FocusPreferences.defaults.dayStartHour;
  int _endHour = FocusPreferences.defaults.dayEndHour;
  bool _weekdaysOnly = FocusPreferences.defaults.weekdaysOnly;
  int _bufferMinutes = FocusPreferences.defaults.bufferMinutes;
  MeetingTimeOfDay _timeOfDay = FocusPreferences.defaults.timeOfDay;
  bool _initialized = false;
  final Set<DateTime> _deselected = <DateTime>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final preferences = context.read<CalendarController>().focusPreferences;
    _blockMinutes = preferences.blockMinutes;
    _blocksPerWeek = preferences.blocksPerWeek;
    _startHour = preferences.dayStartHour;
    _endHour = preferences.dayEndHour;
    _weekdaysOnly = preferences.weekdaysOnly;
    _bufferMinutes = preferences.bufferMinutes;
    _timeOfDay = preferences.timeOfDay;
  }

  FocusPreferences get _currentPreferences => FocusPreferences(
    blockMinutes: _blockMinutes,
    blocksPerWeek: _blocksPerWeek,
    dayStartHour: _startHour,
    dayEndHour: _endHour,
    weekdaysOnly: _weekdaysOnly,
    bufferMinutes: _bufferMinutes,
    timeOfDay: _timeOfDay,
  );

  void _applyPreferences(FocusPreferences next) {
    final fitted = fitFocusWindow(next);
    setState(() {
      _blockMinutes = fitted.blockMinutes;
      _blocksPerWeek = fitted.blocksPerWeek;
      _startHour = fitted.dayStartHour;
      _endHour = fitted.dayEndHour;
      _weekdaysOnly = fitted.weekdaysOnly;
      _bufferMinutes = fitted.bufferMinutes;
      _timeOfDay = fitted.timeOfDay;
      _deselected.clear();
    });
  }

  void _update(FocusPreferences Function(FocusPreferences) change) {
    _applyPreferences(change(_currentPreferences));
  }

  void _toggleSuggestion(DateTime start) {
    setState(() {
      if (!_deselected.remove(start)) _deselected.add(start);
    });
  }

  void _saveAsDefaults(CalendarController controller) {
    controller.setFocusPreferences(_currentPreferences);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final media = MediaQuery.of(context);
    final isPhone = media.size.width < 640;
    final insets = EdgeInsets.fromLTRB(
      isPhone ? 12 : 24,
      (isPhone ? 12 : 28) + media.padding.top,
      isPhone ? 12 : 24,
      (isPhone ? 12 : 28) + media.padding.bottom,
    );
    final availableHeight = math.max(
      280.0,
      media.size.height - insets.vertical,
    );
    final dialogHeight = math.min(704.0, availableHeight);
    final preferences = _currentPreferences;
    final plan = controller.planFocusTime(preferences);
    final selected = <FocusBlockSuggestion>[
      for (final suggestion in plan.suggestions)
        if (!_deselected.contains(suggestion.slot.start)) suggestion,
    ];

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: insets,
      child: SizedBox(
        width: 900,
        height: dialogHeight,
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(isPhone ? 24 : 28),
            side: BorderSide(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 780;
              final header = _FocusDialogHeader(
                onClose: () => Navigator.of(context).pop(),
              );
              final controls = _buildControls(context, controller);
              final panelColor = colors.surfaceMuted.withValues(
                alpha: context.isDark ? 0.55 : 0.62,
              );

              if (wide) {
                return Column(
                  children: [
                    header,
                    Divider(height: 1, color: colors.border),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 292,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                18,
                                20,
                                22,
                              ),
                              child: controls,
                            ),
                          ),
                          VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: colors.border,
                          ),
                          Expanded(
                            child: ColoredBox(
                              color: panelColor,
                              child: Column(
                                children: [
                                  _buildResultsHeader(
                                    context,
                                    controller,
                                    plan,
                                    preferences,
                                    selectedCount: selected.length,
                                  ),
                                  Divider(height: 1, color: colors.border),
                                  Expanded(
                                    child: _buildResults(
                                      context,
                                      controller,
                                      plan,
                                    ),
                                  ),
                                  if (plan.hasSuggestions) ...[
                                    Divider(height: 1, color: colors.border),
                                    _buildApplyBar(context, selected),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }

              return Column(
                children: [
                  header,
                  Divider(height: 1, color: colors.border),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              isPhone ? 16 : 20,
                              16,
                              isPhone ? 16 : 20,
                              16,
                            ),
                            child: controls,
                          ),
                          Divider(height: 1, color: colors.border),
                          ColoredBox(
                            color: panelColor,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildResultsHeader(
                                  context,
                                  controller,
                                  plan,
                                  preferences,
                                  selectedCount: selected.length,
                                ),
                                Divider(height: 1, color: colors.border),
                                _buildResults(
                                  context,
                                  controller,
                                  plan,
                                  shrinkWrap: true,
                                ),
                                if (plan.hasSuggestions) ...[
                                  Divider(height: 1, color: colors.border),
                                  _buildApplyBar(context, selected),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context, CalendarController controller) {
    final colors = context.colors;
    final preferences = _currentPreferences;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _FocusSectionLabel('Block length'),
        const SizedBox(height: 8),
        _FocusSegmented<int>(
          keyPrefix: 'focus-block-minutes',
          value: preferences.blockMinutes,
          options: [
            for (final minutes in focusBlockDurationOptions)
              (value: minutes, label: focusBlockLengthLabel(minutes)),
          ],
          onChanged: (value) {
            _update((prefs) => prefs.copyWith(blockMinutes: value));
          },
        ),
        const SizedBox(height: 18),
        const _FocusSectionLabel('Blocks per week'),
        const SizedBox(height: 8),
        _FocusSegmented<int>(
          keyPrefix: 'focus-blocks',
          value: preferences.blocksPerWeek,
          options: [
            for (final blocks in focusBlocksPerWeekOptions)
              (value: blocks, label: '$blocks'),
          ],
          onChanged: (value) {
            _update((prefs) => prefs.copyWith(blocksPerWeek: value));
          },
        ),
        const SizedBox(height: 6),
        Text(
          'Target for the next 7 days. Existing focus events count toward it.',
          style: TextStyle(
            fontSize: 10.5,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 18),
        const _FocusSectionLabel('Working hours'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _FocusHourDropdown(
                key: const Key('focus-start-hour'),
                value: preferences.dayStartHour,
                hours: _startHours,
                optionKeyPrefix: 'focus-start-hour-option',
                tooltip: 'Earliest focus hour',
                use24Hour: controller.use24Hour,
                onChanged: (hour) {
                  _update((prefs) {
                    final end = hour >= prefs.dayEndHour
                        ? hour + 1
                        : prefs.dayEndHour;
                    return prefs.copyWith(dayStartHour: hour, dayEndHour: end);
                  });
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'to',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textTertiary,
                ),
              ),
            ),
            Expanded(
              child: _FocusHourDropdown(
                key: const Key('focus-end-hour'),
                value: preferences.dayEndHour,
                hours: _endHours,
                optionKeyPrefix: 'focus-end-hour-option',
                tooltip: 'Latest focus end hour',
                use24Hour: controller.use24Hour,
                onChanged: (hour) {
                  _update((prefs) {
                    final start = hour <= prefs.dayStartHour
                        ? hour - 1
                        : prefs.dayStartHour;
                    return prefs.copyWith(
                      dayStartHour: start,
                      dayEndHour: hour,
                    );
                  });
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _FocusWeekdaysOnlyTile(
          value: preferences.weekdaysOnly,
          onChanged: (value) {
            _update((prefs) => prefs.copyWith(weekdaysOnly: value));
          },
        ),
        const SizedBox(height: 18),
        const _FocusSectionLabel('Best time to focus'),
        const SizedBox(height: 8),
        _FocusSegmented<MeetingTimeOfDay>(
          keyPrefix: 'focus-time-of-day',
          keyFor: (value) => value.name,
          value: preferences.timeOfDay,
          options: [
            for (final time in MeetingTimeOfDay.values)
              (value: time, label: time.label),
          ],
          onChanged: (value) {
            _update((prefs) => prefs.copyWith(timeOfDay: value));
          },
        ),
        const SizedBox(height: 18),
        const _FocusSectionLabel('Buffer around events'),
        const SizedBox(height: 8),
        _FocusSegmented<int>(
          keyPrefix: 'focus-buffer',
          value: preferences.bufferMinutes,
          options: [
            for (final minutes in focusBufferOptions)
              (value: minutes, label: minutes == 0 ? 'None' : '$minutes min'),
          ],
          onChanged: (value) {
            _update((prefs) => prefs.copyWith(bufferMinutes: value));
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Every local and connected calendar is checked for busy time. '
          'New blocks land in your Focus calendar and can be moved or deleted anytime.',
          style: TextStyle(
            fontSize: 11.2,
            height: 1.45,
            fontWeight: FontWeight.w500,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 16),
        _buildSavePreferences(controller),
      ],
    );
  }

  Widget _buildSavePreferences(CalendarController controller) {
    final colors = context.colors;
    final saved = _currentPreferences == controller.focusPreferences;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: colors.primarySoft.withValues(
          alpha: context.isDark ? 0.42 : 0.55,
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: colors.primary.withValues(alpha: context.isDark ? 0.34 : 0.18),
        ),
      ),
      child: Row(
        children: [
          Icon(
            saved ? Icons.check_circle_rounded : Icons.tune_rounded,
            size: 16,
            color: colors.primary,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              saved
                  ? 'Saved as your focus defaults.'
                  : 'Like these choices? Keep them for next time.',
              style: TextStyle(
                fontSize: 10.8,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: saved
                ? 'These choices are already saved'
                : 'Save these choices as your focus preferences',
            child: TextButton(
              key: const Key('focus-save-preferences'),
              onPressed: saved ? null : () => _saveAsDefaults(controller),
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                disabledForegroundColor: colors.primary.withValues(alpha: 0.55),
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(saved ? 'Saved' : 'Save'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsHeader(
    BuildContext context,
    CalendarController controller,
    FocusSchedulePlan plan,
    FocusPreferences preferences, {
    required int selectedCount,
  }) {
    final colors = context.colors;
    final startLabel = formatHourLabel(
      preferences.dayStartHour,
      use24Hour: controller.use24Hour,
    );
    final endLabel = formatHourLabel(
      preferences.dayEndHour,
      use24Hour: controller.use24Hour,
    );
    final summaryParts = <String>[
      'Next 7 days',
      focusBlockLengthLabel(preferences.blockMinutes),
      '$startLabel–$endLabel',
      if (preferences.bufferMinutes > 0)
        '${preferences.bufferMinutes} min buffer',
      if (preferences.timeOfDay != MeetingTimeOfDay.any)
        '${preferences.timeOfDay.label} focus',
    ];
    final summary = summaryParts.join(' · ');
    final plannedAfter = math.min(
      plan.targetBlocks,
      plan.existingBlocks + selectedCount,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Your focus week',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                    height: 1.2,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  summary,
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  plan.isComplete
                      ? 'Your focus goal for the next 7 days is already met.'
                      : 'Pick the clear blocks you want to protect, then add them in one go.',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            key: const Key('focus-plan-count'),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              plan.isComplete
                  ? '${plan.existingBlocks}/${plan.targetBlocks} planned'
                  : '$plannedAfter of ${plan.targetBlocks} planned',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                height: 1.15,
                color: colors.primary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResults(
    BuildContext context,
    CalendarController controller,
    FocusSchedulePlan plan, {
    bool shrinkWrap = false,
  }) {
    final colors = context.colors;
    final focusColor = context.categoryForeground(
      controller.categoryById(focusCategoryId).color,
    );

    if (plan.isComplete) {
      final count = plan.existingBlocks;
      final goal = plan.targetBlocks;
      return ListView(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: EmptyState(
              key: const Key('focus-goal-met'),
              icon: Icons.check_circle_outline_rounded,
              title: 'Focus week covered',
              message:
                  'You already have $count focus block${count == 1 ? '' : 's'} '
                  'in the next 7 days, meeting your goal of $goal.\n'
                  'Raise the weekly goal or trim a block to make room for more.',
              compact: true,
            ),
          ),
        ],
      );
    }

    if (plan.suggestions.isEmpty) {
      return ListView(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: const [
          Padding(
            padding: EdgeInsets.only(top: 22),
            child: EmptyState(
              key: Key('focus-empty-state'),
              icon: Icons.event_busy_rounded,
              title: 'No clear focus blocks found',
              message:
                  'Nothing fits those filters. Try a shorter block,\n'
                  'wider working hours or a smaller buffer.',
              compact: true,
            ),
          ),
        ],
      );
    }

    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded, size: 15, color: colors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Suggested focus blocks',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.15,
                  height: 1.2,
                  color: colors.textPrimary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'AUTO',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  height: 1.15,
                  color: colors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          'Ranked around your preferred time of day, open days and breathing room.',
          style: TextStyle(
            fontSize: 10.8,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 10),
        for (var index = 0; index < plan.suggestions.length; index++) ...[
          if (index > 0) const SizedBox(height: 8),
          _FocusSuggestionCard(
            key: Key(_suggestionKey(plan.suggestions[index].slot.start)),
            suggestion: plan.suggestions[index],
            dayLabel: _dayLabel(
              plan.suggestions[index].slot.start,
              controller.today,
            ),
            selected: !_deselected.contains(plan.suggestions[index].slot.start),
            focusColor: focusColor,
            use24Hour: controller.use24Hour,
            onTap: () => _toggleSuggestion(plan.suggestions[index].slot.start),
          ),
        ],
      ],
    );
  }

  Widget _buildApplyBar(
    BuildContext context,
    List<FocusBlockSuggestion> selected,
  ) {
    final colors = context.colors;
    final count = selected.length;
    final summary = count == 0
        ? 'Select at least one block to add.'
        : '$count block${count == 1 ? '' : 's'} selected · '
              '${focusBlockLengthLabel(_blockMinutes)} each';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              summary,
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            key: const Key('focus-apply-button'),
            onPressed: count == 0
                ? null
                : () =>
                      Navigator.of(context)
                          .pop(List<FocusBlockSuggestion>.of(selected)),
            icon: const Icon(Icons.center_focus_strong_rounded, size: 17),
            label: Text(
              count == 0
                  ? 'Select a block'
                  : count == 1
                  ? 'Add 1 focus block'
                  : 'Add $count focus blocks',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: colors.border,
              disabledForegroundColor: colors.textTertiary,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _dayLabel(DateTime day, DateTime today) {
    if (isSameDay(day, today)) return 'Today';
    if (isSameDay(day, addDays(today, 1))) return 'Tomorrow';
    return mediumDateLabel(day);
  }

  static String _suggestionKey(DateTime start) {
    String two(int value) => value.toString().padLeft(2, '0');
    return 'focus-suggestion-${start.year}${two(start.month)}${two(start.day)}-'
        '${two(start.hour)}${two(start.minute)}';
  }
}

class _FocusDialogHeader extends StatelessWidget {
  const _FocusDialogHeader({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isPhone = MediaQuery.sizeOf(context).width < 640;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isPhone ? 16 : 20,
        isPhone ? 14 : 18,
        12,
        isPhone ? 12 : 16,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 38,
            decoration: BoxDecoration(
              gradient: Brand.primaryGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.center_focus_strong_rounded,
              size: 21,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Auto-schedule focus',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                    height: 1.2,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Clear runs of deep work, placed around your commitments.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Close auto-schedule focus',
            child: Material(
              color: colors.surfaceMuted,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
                side: BorderSide(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('focus-dialog-close'),
                onTap: onClose,
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.close_rounded,
                    size: 19,
                    color: colors.textSecondary,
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

class _FocusSectionLabel extends StatelessWidget {
  const _FocusSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        height: 1.2,
        color: context.colors.textTertiary,
      ),
    );
  }
}

class _FocusSegmented<T> extends StatelessWidget {
  const _FocusSegmented({
    required this.keyPrefix,
    required this.value,
    required this.options,
    required this.onChanged,
    this.keyFor,
  });

  final String keyPrefix;
  final T value;
  final List<({T value, String label})> options;
  final ValueChanged<T> onChanged;
  final String Function(T value)? keyFor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: _FocusSegmentButton(
                key: Key(
                  '$keyPrefix-${keyFor?.call(option.value) ?? option.value}',
                ),
                label: option.label,
                active: option.value == value,
                onTap: () => onChanged(option.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _FocusSegmentButton extends StatelessWidget {
  const _FocusSegmentButton({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(8);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Material(
        color: active ? colors.surface : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.05),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  letterSpacing: -0.05,
                  color: active ? colors.textPrimary : colors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusHourDropdown extends StatelessWidget {
  const _FocusHourDropdown({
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
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: colors.surfaceMuted,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, size: 15, color: colors.textSecondary),
            const SizedBox(width: 6),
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
              size: 17,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusWeekdaysOnlyTile extends StatelessWidget {
  const _FocusWeekdaysOnlyTile({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 6, 8, 6),
      decoration: BoxDecoration(
        color: colors.surfaceMuted.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.weekend_outlined, size: 17, color: colors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Weekdays only',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Skip Saturday & Sunday',
                  style: TextStyle(
                    fontSize: 10.2,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: const Key('focus-weekdays-only'),
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: colors.primary,
            inactiveThumbColor: colors.surface,
            inactiveTrackColor: colors.borderStrong,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

class _FocusSuggestionCard extends StatelessWidget {
  const _FocusSuggestionCard({
    super.key,
    required this.suggestion,
    required this.dayLabel,
    required this.selected,
    required this.focusColor,
    required this.use24Hour,
    required this.onTap,
  });

  final FocusBlockSuggestion suggestion;
  final String dayLabel;
  final bool selected;
  final Color focusColor;
  final bool use24Hour;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = colors.primary;
    final slot = suggestion.slot;
    final startLabel = formatClock(slot.start, use24Hour: use24Hour);
    final endLabel = formatClock(slot.end, use24Hour: use24Hour);
    final length = focusBlockLengthLabel(slot.duration.inMinutes);
    final radius = BorderRadius.circular(14);
    return Tooltip(
      message: selected
          ? 'Included · tap to leave out ${mediumDateLabel(slot.start)}, '
                '$startLabel–$endLabel'
          : 'Left out · tap to include ${mediumDateLabel(slot.start)}, '
                '$startLabel–$endLabel',
      child: Material(
        color: selected
            ? colors.surface
            : colors.surfaceMuted.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected
                ? accent.withValues(alpha: context.isDark ? 0.44 : 0.26)
                : colors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: accent.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 11, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: selected
                        ? context.categoryTint(
                            focusColor,
                            lightAlpha: 0.16,
                            darkAlpha: 0.26,
                          )
                        : colors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? focusColor.withValues(alpha: 0.3)
                          : colors.border,
                    ),
                  ),
                  child: Icon(
                    Icons.center_focus_strong_rounded,
                    size: 18,
                    color: selected ? focusColor : colors.textTertiary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? colors.primarySoft.withValues(alpha: 0.8)
                                  : colors.surfaceMuted,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              dayLabel,
                              style: TextStyle(
                                fontSize: 9.8,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.1,
                                height: 1.15,
                                color: selected
                                    ? colors.primary
                                    : colors.textTertiary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              length,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.8,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$startLabel – $endLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.15,
                          height: 1.2,
                          color: selected
                              ? colors.textPrimary
                              : colors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        suggestion.reason,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.8,
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.add_circle_outline_rounded,
                  size: 20,
                  color: selected ? accent : colors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
