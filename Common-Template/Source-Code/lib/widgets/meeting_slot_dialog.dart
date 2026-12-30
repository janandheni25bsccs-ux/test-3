import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_connection.dart';
import '../models/meeting_slot.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'calendar_connections.dart';
import 'empty_state.dart';
import 'event_editor_dialog.dart';

/// Opens the meeting-slot finder. Choosing a slot closes the finder and opens
/// the event editor prefilled with that title, date and time range.
Future<void> showMeetingSlotDialog(BuildContext context) async {
  final slot = await showDialog<MeetingSlot>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (_) => const FindMeetingTimeDialog(),
  );
  if (!context.mounted || slot == null) return;
  await showEventEditor(
    context,
    initialTitle: 'Meeting',
    initialDate: dateOnly(slot.start),
    initialStart: timeOfDayFromDate(slot.start),
    initialEnd: timeOfDayFromDate(slot.end),
  );
}

/// Responsive "Find a time" dialog. The left side describes which slots to
/// look for; the right side groups clear slots by day so one can be booked.
class FindMeetingTimeDialog extends StatefulWidget {
  const FindMeetingTimeDialog({super.key});

  @override
  State<FindMeetingTimeDialog> createState() => _FindMeetingTimeDialogState();
}

class _FindMeetingTimeDialogState extends State<FindMeetingTimeDialog> {
  static const int _collapsedSlotsPerDay = 3;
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

  int _durationMinutes = 30;
  int _daysAhead = 7;
  int _startHour = 9;
  int _endHour = 17;
  bool _weekdaysOnly = true;
  int _bufferMinutes = 0;
  MeetingTimeOfDay _timeOfDay = MeetingTimeOfDay.any;
  bool _includeLocal = true;
  bool _sourcesInitialized = false;
  final Set<String> _selectedConnectionIds = <String>{};
  final Set<String> _expandedDays = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sourcesInitialized) return;
    _sourcesInitialized = true;
    final controller = context.read<CalendarController>();
    final preferences = controller.meetingPreferences;
    _durationMinutes = preferences.durationMinutes;
    _daysAhead = preferences.daysAhead;
    _startHour = preferences.dayStartHour;
    _endHour = preferences.dayEndHour;
    _weekdaysOnly = preferences.weekdaysOnly;
    _bufferMinutes = preferences.bufferMinutes;
    _timeOfDay = preferences.timeOfDay;
    _selectedConnectionIds.addAll(
      controller.connections
          .where((connection) => connection.enabled)
          .map((connection) => connection.id),
    );
  }

  MeetingPreferences get _currentPreferences => MeetingPreferences(
    durationMinutes: _durationMinutes,
    daysAhead: _daysAhead,
    dayStartHour: _startHour,
    dayEndHour: _endHour,
    weekdaysOnly: _weekdaysOnly,
    bufferMinutes: _bufferMinutes,
    timeOfDay: _timeOfDay,
  );

  void _saveAsDefaults(CalendarController controller) {
    controller.setMeetingPreferences(_currentPreferences);
  }

  /// Applies a filter change and collapses expanded days, since the list of
  /// slots they were expanded for just changed.
  void _updateQuery(VoidCallback update) {
    setState(() {
      update();
      _expandedDays.clear();
    });
  }

  void _setStartHour(int hour) {
    _updateQuery(() {
      _startHour = hour;
      if (_endHour <= _startHour) _endHour = math.min(23, _startHour + 1);
    });
  }

  void _setEndHour(int hour) {
    _updateQuery(() {
      _endHour = hour;
      if (_startHour >= _endHour) _startHour = math.max(6, _endHour - 1);
    });
  }

  void _toggleConnection(String id) {
    _updateQuery(() {
      if (!_selectedConnectionIds.remove(id)) {
        _selectedConnectionIds.add(id);
      }
    });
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
    final query = MeetingSlotQuery(
      durationMinutes: _durationMinutes,
      daysAhead: _daysAhead,
      dayStartMinutes: _startHour * 60,
      dayEndMinutes: _endHour * 60,
      weekdaysOnly: _weekdaysOnly,
      includeLocal: _includeLocal,
      connectionIds: Set<String>.of(_selectedConnectionIds),
      bufferMinutes: _bufferMinutes,
      timeOfDay: _timeOfDay,
    );
    final slots = controller.findMeetingSlots(query);
    final suggestions = controller.suggestedMeetingSlots(query);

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
              final header = _DialogHeader(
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
                                    slots,
                                  ),
                                  Divider(height: 1, color: colors.border),
                                  Expanded(
                                    child: _buildResultsList(
                                      context,
                                      controller,
                                      slots,
                                      suggestions,
                                    ),
                                  ),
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
                                _buildResultsHeader(context, controller, slots),
                                Divider(height: 1, color: colors.border),
                                _buildResultsList(
                                  context,
                                  controller,
                                  slots,
                                  suggestions,
                                  shrinkWrap: true,
                                ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Meeting length'),
        const SizedBox(height: 8),
        _DurationOptions(
          value: _durationMinutes,
          options: [
            for (final minutes in meetingDurationOptions)
              (value: minutes, label: _durationLabel(minutes)),
          ],
          onChanged: (value) {
            _updateQuery(() => _durationMinutes = value);
          },
        ),
        const SizedBox(height: 18),
        const _SectionLabel('Search window'),
        const SizedBox(height: 8),
        _SegmentedOptions<int>(
          keyPrefix: 'meeting-days',
          value: _daysAhead,
          options: [
            for (final days in meetingSearchWindowOptions)
              (value: days, label: '$days days'),
          ],
          onChanged: (value) {
            _updateQuery(() => _daysAhead = value);
          },
        ),
        const SizedBox(height: 18),
        const _SectionLabel('Working hours'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _HourDropdown(
                key: const Key('meeting-start-hour'),
                value: _startHour,
                hours: _startHours,
                optionKeyPrefix: 'meeting-start-hour-option',
                tooltip: 'Earliest start hour',
                use24Hour: controller.use24Hour,
                onChanged: _setStartHour,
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
              child: _HourDropdown(
                key: const Key('meeting-end-hour'),
                value: _endHour,
                hours: _endHours,
                optionKeyPrefix: 'meeting-end-hour-option',
                tooltip: 'Latest end hour',
                use24Hour: controller.use24Hour,
                onChanged: _setEndHour,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _WeekdaysOnlyTile(
          value: _weekdaysOnly,
          onChanged: (value) {
            _updateQuery(() => _weekdaysOnly = value);
          },
        ),
        const SizedBox(height: 18),
        const _SectionLabel('Time of day'),
        const SizedBox(height: 8),
        _SegmentedOptions<MeetingTimeOfDay>(
          keyPrefix: 'meeting-time-of-day',
          keyFor: (value) => value.name,
          value: _timeOfDay,
          options: [
            for (final time in MeetingTimeOfDay.values)
              (value: time, label: time.label),
          ],
          onChanged: (value) {
            _updateQuery(() => _timeOfDay = value);
          },
        ),
        const SizedBox(height: 18),
        const _SectionLabel('Buffer between meetings'),
        const SizedBox(height: 8),
        _SegmentedOptions<int>(
          keyPrefix: 'meeting-buffer',
          value: _bufferMinutes,
          options: [
            for (final minutes in meetingBufferOptions)
              (value: minutes, label: minutes == 0 ? 'None' : '$minutes min'),
          ],
          onChanged: (value) {
            _updateQuery(() => _bufferMinutes = value);
          },
        ),
        const SizedBox(height: 18),
        const _SectionLabel('Calendars to check'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            _SourceChip(
              key: const Key('meeting-source-local'),
              label: 'My calendar',
              color: colors.primary,
              icon: Icons.event_note_rounded,
              selected: _includeLocal,
              onTap: () {
                _updateQuery(() => _includeLocal = !_includeLocal);
              },
            ),
            for (final connection in controller.connections)
              _SourceChip(
                key: Key('meeting-source-${connection.id}'),
                label: connection.name,
                color: connection.color,
                provider: connection.provider,
                size: 22,
                selected: _selectedConnectionIds.contains(connection.id),
                onTap: () => _toggleConnection(connection.id),
              ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          controller.connections.isEmpty
              ? 'Busy time from your calendar is skipped. Connect a calendar in Settings to check it here too.'
              : 'Busy time from the selected calendars is skipped, so every slot you see is clear.',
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
    final saved = _currentPreferences == controller.meetingPreferences;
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
                  ? 'Saved as your meeting defaults.'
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
                : 'Save these choices as your meeting preferences',
            child: TextButton(
              key: const Key('meeting-save-preferences'),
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
    List<MeetingSlot> slots,
  ) {
    final colors = context.colors;
    final duration = _durationLabel(_durationMinutes);
    final startLabel = formatHourLabel(
      _startHour,
      use24Hour: controller.use24Hour,
    );
    final endLabel = formatHourLabel(_endHour, use24Hour: controller.use24Hour);
    final summaryParts = <String>[
      'Next $_daysAhead days',
      duration,
      '$startLabel–$endLabel',
      if (_bufferMinutes > 0) '$_bufferMinutes min buffer',
      if (_timeOfDay != MeetingTimeOfDay.any) '${_timeOfDay.label} focus',
    ];
    final summary = summaryParts.join(' · ');
    final countLabel = '${slots.length} slot${slots.length == 1 ? '' : 's'}';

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
                  'Available times',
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
                  'Pick a suggestion or any clear slot to add it.',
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
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              countLabel,
              key: const Key('meeting-slot-count'),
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

  Widget _buildResultsList(
    BuildContext context,
    CalendarController controller,
    List<MeetingSlot> slots,
    List<MeetingSuggestion> suggestions, {
    bool shrinkWrap = false,
  }) {
    if (slots.isEmpty) {
      return ListView(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: const [
          Padding(
            padding: EdgeInsets.only(top: 22),
            child: EmptyState(
              key: Key('meeting-empty-state'),
              icon: Icons.event_busy_rounded,
              title: 'No clear slots found',
              message: 'Nothing fits those filters. Try a shorter meeting,\nwider working hours or a longer search window.',
              compact: true,
            ),
          ),
        ],
      );
    }

    final groups = <DateTime, List<MeetingSlot>>{};
    for (final slot in slots) {
      groups.putIfAbsent(dateOnly(slot.start), () => []).add(slot);
    }
    final firstSlot = slots.first;
    final colors = context.colors;
    final children = <Widget>[];
    if (suggestions.isNotEmpty) {
      children.add(_buildSuggestions(context, controller, suggestions));
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 14),
          child: Divider(height: 1, color: colors.border),
        ),
      );
    }
    for (final entry in groups.entries) {
      final day = entry.key;
      final daySlots = entry.value;
      final key = dateKey(day);
      final expanded = _expandedDays.contains(key);
      final visible = expanded
          ? daySlots
          : daySlots.take(_collapsedSlotsPerDay).toList(growable: false);
      final hiddenCount = daySlots.length - _collapsedSlotsPerDay;

      children.add(
        _DayHeader(
          label: _dayLabel(day, controller.today),
          count: daySlots.length,
        ),
      );
      children.add(const SizedBox(height: 8));
      children.add(
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in visible)
              _SlotTile(
                key: Key(_slotKey(slot.start)),
                slot: slot,
                use24Hour: controller.use24Hour,
                earliest: identical(slot, firstSlot),
                onTap: () => Navigator.of(context).pop(slot),
              ),
          ],
        ),
      );
      if (hiddenCount > 0) {
        children.add(const SizedBox(height: 4));
        children.add(
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: Key('meeting-day-more-$key'),
              onPressed: () {
                setState(() {
                  if (!_expandedDays.remove(key)) _expandedDays.add(key);
                });
              },
              icon: Icon(
                expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 16,
              ),
              label: Text(expanded ? 'Show fewer' : 'Show $hiddenCount more'),
              style: TextButton.styleFrom(
                foregroundColor: context.colors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        );
      }
      children.add(const SizedBox(height: 14));
    }

    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      children: children,
    );
  }

  Widget _buildSuggestions(
    BuildContext context,
    CalendarController controller,
    List<MeetingSuggestion> suggestions,
  ) {
    final colors = context.colors;
    return Column(
      key: const Key('meeting-suggestions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded, size: 15, color: colors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Suggested for you',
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
          switch (_timeOfDay) {
            MeetingTimeOfDay.any =>
              'Ranked by time of day, breathing room and how soon they are.',
            MeetingTimeOfDay.morning => 'Ranked around your morning preference, breathing room and how soon they are.',
            MeetingTimeOfDay.afternoon => 'Ranked around your afternoon preference, breathing room and how soon they are.',
          },
          style: TextStyle(
            fontSize: 10.8,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: colors.textTertiary,
          ),
        ),
        const SizedBox(height: 10),
        for (var index = 0; index < suggestions.length; index++) ...[
          if (index > 0) const SizedBox(height: 7),
          _SuggestionCard(
            key: Key(_suggestionKey(suggestions[index].slot.start)),
            suggestion: suggestions[index],
            dayLabel: _suggestionDayLabel(
              suggestions[index].slot.start,
              controller.today,
            ),
            best: index == 0,
            use24Hour: controller.use24Hour,
            onTap: () => Navigator.of(context).pop(suggestions[index].slot),
          ),
        ],
      ],
    );
  }

  static String _durationLabel(int minutes) {
    if (minutes == 60) return '1 hour';
    return '$minutes min';
  }

  static String _dayLabel(DateTime day, DateTime today) {
    if (isSameDay(day, today)) return 'Today · ${mediumDateLabel(day)}';
    if (isSameDay(day, addDays(today, 1))) {
      return 'Tomorrow · ${mediumDateLabel(day)}';
    }
    return mediumDateLabel(day);
  }

  static String _suggestionDayLabel(DateTime day, DateTime today) {
    if (isSameDay(day, today)) return 'Today';
    if (isSameDay(day, addDays(today, 1))) return 'Tomorrow';
    return mediumDateLabel(day);
  }

  static String _slotKey(DateTime start) {
    String two(int value) => value.toString().padLeft(2, '0');
    return 'meeting-slot-${start.year}${two(start.month)}${two(start.day)}-'
        '${two(start.hour)}${two(start.minute)}';
  }

  static String _suggestionKey(DateTime start) {
    String two(int value) => value.toString().padLeft(2, '0');
    return 'meeting-suggestion-${start.year}${two(start.month)}${two(start.day)}-'
        '${two(start.hour)}${two(start.minute)}';
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({required this.onClose});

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
            child: Icon(
              Icons.event_available_rounded,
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
                  'Find a time',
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
                  'Suggesting clear times that match your meeting preferences.',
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
            message: 'Close find a time',
            child: Material(
              color: colors.surfaceMuted,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
                side: BorderSide(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('meeting-dialog-close'),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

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

class _SegmentedOptions<T> extends StatelessWidget {
  const _SegmentedOptions({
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
              child: _SegmentButton(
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

class _DurationButton extends StatelessWidget {
  const _DurationButton({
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Material(
        color: active ? colors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.05),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? colors.primary : colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationOptions extends StatelessWidget {
  const _DurationOptions({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final int value;
  final List<({int value, String label})> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: _DurationButton(
                key: Key('meeting-duration-${option.value}'),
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

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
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

class _HourDropdown extends StatelessWidget {
  const _HourDropdown({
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

class _WeekdaysOnlyTile extends StatelessWidget {
  const _WeekdaysOnlyTile({required this.value, required this.onChanged});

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
            key: const Key('meeting-weekdays-only'),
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

class _SourceChip extends StatelessWidget {
  const _SourceChip({
    super.key,
    required this.label,
    required this.color,
    this.provider,
    this.icon,
    this.size = 22,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final CalendarProvider? provider;
  final IconData? icon;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = context.categoryForeground(color);
    final radius = BorderRadius.circular(11);
    return Tooltip(
      message: selected ? 'Stop checking $label' : 'Check $label',
      child: Material(
        color: selected
            ? Color.alphaBlend(
                color.withValues(alpha: context.isDark ? 0.22 : 0.10),
                colors.surface,
              )
            : colors.surfaceMuted.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected
                ? color.withValues(alpha: context.isDark ? 0.58 : 0.42)
                : colors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (provider != null)
                  ConnectionBadge(
                    provider: provider!,
                    colorValue: color.toARGB32(),
                    size: size,
                  )
                else
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: selected
                          ? Color.alphaBlend(
                              color.withValues(
                                alpha: context.isDark ? 0.24 : 0.14,
                              ),
                              colors.surface,
                            )
                          : colors.surfaceMuted,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: selected
                            ? color.withValues(alpha: 0.32)
                            : colors.border,
                      ),
                    ),
                    child: Icon(
                      icon ?? Icons.event_note_rounded,
                      size: size * 0.58,
                      color: selected ? fg : colors.textTertiary,
                    ),
                  ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 142),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.05,
                      color: selected
                          ? colors.textPrimary
                          : colors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.add_circle_outline_rounded,
                  size: 14,
                  color: selected ? fg : colors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.1,
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$count slot${count == 1 ? '' : 's'}',
          style: TextStyle(
            fontSize: 10.8,
            fontWeight: FontWeight.w600,
            color: colors.textTertiary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    super.key,
    required this.suggestion,
    required this.dayLabel,
    required this.best,
    required this.use24Hour,
    required this.onTap,
  });

  final MeetingSuggestion suggestion;
  final String dayLabel;
  final bool best;
  final bool use24Hour;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = colors.primary;
    final slot = suggestion.slot;
    final startLabel = formatClock(slot.start, use24Hour: use24Hour);
    final endLabel = formatClock(slot.end, use24Hour: use24Hour);
    final radius = BorderRadius.circular(14);
    return Tooltip(
      message:
          '${best ? 'Best suggested' : 'Suggested'} · Book ${mediumDateLabel(slot.start)}, $startLabel–$endLabel',
      child: Material(
        color: best
            ? colors.primarySoft.withValues(alpha: context.isDark ? 0.58 : 0.72)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: best
                ? accent.withValues(alpha: context.isDark ? 0.50 : 0.32)
                : colors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: accent.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 11, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: best ? accent : colors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    best
                        ? Icons.auto_awesome_rounded
                        : Icons.event_available_rounded,
                    size: 18,
                    color: best ? Colors.white : accent,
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
                              color: best
                                  ? accent
                                  : colors.primarySoft.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              best ? 'Best match' : 'Good option',
                              style: TextStyle(
                                fontSize: 9.8,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.15,
                                height: 1.15,
                                color: best
                                    ? Colors.white
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              dayLabel,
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
                          color: best ? accent : colors.textPrimary,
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
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: best ? accent : colors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({
    super.key,
    required this.slot,
    required this.use24Hour,
    required this.earliest,
    required this.onTap,
  });

  final MeetingSlot slot;
  final bool use24Hour;
  final bool earliest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = colors.primary;
    final startLabel = formatClock(slot.start, use24Hour: use24Hour);
    final endLabel = formatClock(slot.end, use24Hour: use24Hour);
    final radius = BorderRadius.circular(11);
    return Tooltip(
      message:
          '${earliest ? 'Earliest available · ' : ''}Book ${mediumDateLabel(slot.start)}, $startLabel–$endLabel',
      child: Material(
        color: earliest
            ? colors.primarySoft.withValues(alpha: context.isDark ? 0.62 : 0.72)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: earliest
                ? accent.withValues(alpha: context.isDark ? 0.52 : 0.36)
                : colors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: accent.withValues(alpha: 0.06),
          child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (earliest) ...[
                      Icon(Icons.bolt_rounded, size: 12, color: accent),
                      const SizedBox(width: 2),
                    ],
                    Text(
                      startLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.1,
                        height: 1.15,
                        color: earliest ? accent : colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'to $endLabel',
                  style: TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    color: colors.textSecondary,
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
