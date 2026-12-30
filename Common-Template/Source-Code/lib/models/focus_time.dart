import 'meeting_slot.dart';

/// Category that stores protected deep-work blocks.
const String focusCategoryId = 'focus';

/// Title and description given to automatically scheduled focus blocks.
const String focusBlockTitle = 'Focus block';
const String focusBlockDescription =
    'Protected focus time placed automatically around your calendar. '
    'Move, edit or delete it like any other event.';

/// Length choices (in minutes) for an automatic focus block.
const List<int> focusBlockDurationOptions = <int>[45, 60, 90, 120];

/// Weekly goal choices for how many focus blocks to protect.
const List<int> focusBlocksPerWeekOptions = <int>[2, 3, 4, 5];

/// Buffer choices (in minutes) kept clear around other timed events.
const List<int> focusBufferOptions = <int>[0, 15, 30];

/// Short human label for a focus block length, e.g. "90 min" or "2 hours".
String focusBlockLengthLabel(int minutes) {
  if (minutes == 60) return '1 hour';
  if (minutes == 120) return '2 hours';
  return '$minutes min';
}

/// Deterministic id for an automatic focus block starting at [start].
///
/// Keeping the id tied to the start time makes re-applying the same preview
/// idempotent instead of stacking duplicate blocks on the same slot.
String focusBlockId(DateTime start) {
  String two(int value) => value.toString().padLeft(2, '0');
  return 'focus_block_${start.year}${two(start.month)}${two(start.day)}_'
      '${two(start.hour)}${two(start.minute)}';
}

/// Saved rules used by automatic focus-time scheduling.
///
/// These describe the shape of a healthy focus week rather than hard calendar
/// rules: the scheduler uses them to look for clear blocks, and every value
/// can still be adjusted for one preview. Stored alongside the rest of the
/// app's saved preferences.
class FocusPreferences {
  const FocusPreferences({
    this.blockMinutes = 90,
    this.blocksPerWeek = 4,
    this.dayStartHour = 9,
    this.dayEndHour = 17,
    this.weekdaysOnly = true,
    this.bufferMinutes = 15,
    this.timeOfDay = MeetingTimeOfDay.morning,
  });

  static const FocusPreferences defaults = FocusPreferences();

  final int blockMinutes;

  /// Target number of focus blocks in the next seven calendar days.
  final int blocksPerWeek;
  final int dayStartHour;
  final int dayEndHour;
  final bool weekdaysOnly;

  /// Minutes kept clear before and after existing timed events.
  final int bufferMinutes;

  /// Preferred part of the day used when ranking blocks.
  final MeetingTimeOfDay timeOfDay;

  int get dayStartMinutes => dayStartHour * 60;
  int get dayEndMinutes => dayEndHour * 60;

  /// Availability rules for a focus block, always searching the next 7 days.
  MeetingSlotQuery toQuery() {
    return MeetingSlotQuery(
      durationMinutes: blockMinutes,
      daysAhead: 7,
      dayStartMinutes: dayStartMinutes,
      dayEndMinutes: dayEndMinutes,
      weekdaysOnly: weekdaysOnly,
      stepMinutes: 15,
      bufferMinutes: bufferMinutes,
      timeOfDay: timeOfDay,
    );
  }

  FocusPreferences copyWith({
    int? blockMinutes,
    int? blocksPerWeek,
    int? dayStartHour,
    int? dayEndHour,
    bool? weekdaysOnly,
    int? bufferMinutes,
    MeetingTimeOfDay? timeOfDay,
  }) {
    return FocusPreferences(
      blockMinutes: blockMinutes ?? this.blockMinutes,
      blocksPerWeek: blocksPerWeek ?? this.blocksPerWeek,
      dayStartHour: dayStartHour ?? this.dayStartHour,
      dayEndHour: dayEndHour ?? this.dayEndHour,
      weekdaysOnly: weekdaysOnly ?? this.weekdaysOnly,
      bufferMinutes: bufferMinutes ?? this.bufferMinutes,
      timeOfDay: timeOfDay ?? this.timeOfDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'blockMinutes': blockMinutes,
    'blocksPerWeek': blocksPerWeek,
    'dayStartHour': dayStartHour,
    'dayEndHour': dayEndHour,
    'weekdaysOnly': weekdaysOnly,
    'bufferMinutes': bufferMinutes,
    'timeOfDay': timeOfDay.name,
  };

  factory FocusPreferences.fromJson(Map<String, dynamic> json) {
    final minutes = _choiceFromJson(
      json['blockMinutes'],
      focusBlockDurationOptions,
      90,
    );
    final blocks = _choiceFromJson(
      json['blocksPerWeek'],
      focusBlocksPerWeekOptions,
      4,
    );
    var startHour = _rangeFromJson(json['dayStartHour'], 6, 21, 9);
    var endHour = _rangeFromJson(json['dayEndHour'], 7, 23, 17);
    if (endHour <= startHour || (endHour - startHour) * 60 < minutes) {
      startHour = 9;
      endHour = 17;
    }
    return FocusPreferences(
      blockMinutes: minutes,
      blocksPerWeek: blocks,
      dayStartHour: startHour,
      dayEndHour: endHour,
      weekdaysOnly: json['weekdaysOnly'] is bool
          ? json['weekdaysOnly'] as bool
          : true,
      bufferMinutes: _choiceFromJson(
        json['bufferMinutes'],
        focusBufferOptions,
        15,
      ),
      timeOfDay: _focusTimeOfDayFromJson(json['timeOfDay']),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FocusPreferences &&
          other.blockMinutes == blockMinutes &&
          other.blocksPerWeek == blocksPerWeek &&
          other.dayStartHour == dayStartHour &&
          other.dayEndHour == dayEndHour &&
          other.weekdaysOnly == weekdaysOnly &&
          other.bufferMinutes == bufferMinutes &&
          other.timeOfDay == timeOfDay;

  @override
  int get hashCode => Object.hash(
    blockMinutes,
    blocksPerWeek,
    dayStartHour,
    dayEndHour,
    weekdaysOnly,
    bufferMinutes,
    timeOfDay,
  );

  @override
  String toString() =>
      'FocusPreferences($blockMinutes min × $blocksPerWeek, '
      '$dayStartHour–$dayEndHour, buffer $bufferMinutes, '
      'weekdaysOnly: $weekdaysOnly, ${timeOfDay.name})';
}

/// Makes sure the preferred working window can fit at least one block.
///
/// Used after the user changes a block length or a working hour, so the
/// window adjusts predictably instead of falling back to defaults. When the
/// window is too short, the end moves later; if it would pass 23:00, the
/// start moves earlier instead.
FocusPreferences fitFocusWindow(FocusPreferences preferences) {
  final minHours = (preferences.blockMinutes / 60).ceil();
  if (preferences.dayEndHour - preferences.dayStartHour >= minHours) {
    return preferences;
  }
  var start = preferences.dayStartHour;
  var end = preferences.dayEndHour;
  if (start + minHours <= 23) {
    end = start + minHours;
  } else {
    end = 23;
    start = end - minHours;
  }
  return preferences.copyWith(
    dayStartHour: start.clamp(6, 21),
    dayEndHour: end.clamp(7, 23),
  );
}

int _choiceFromJson(Object? raw, List<int> allowed, int fallback) {
  final value = raw is num ? raw.toInt() : fallback;
  return allowed.contains(value) ? value : fallback;
}

int _rangeFromJson(Object? raw, int min, int max, int fallback) {
  if (raw is! num) return fallback;
  final value = raw.toInt();
  if (value < min || value > max) return fallback;
  return value;
}

MeetingTimeOfDay _focusTimeOfDayFromJson(Object? raw) {
  if (raw is! String) return MeetingTimeOfDay.morning;
  for (final value in MeetingTimeOfDay.values) {
    if (value.name == raw) return value;
  }
  return MeetingTimeOfDay.morning;
}

/// A proposed deep-work block produced by automatic focus scheduling.
class FocusBlockSuggestion {
  const FocusBlockSuggestion({
    required this.slot,
    required this.score,
    required this.reason,
  });

  final MeetingSlot slot;

  /// Ranking score; higher means a better fit for focused work.
  final int score;

  /// Short explanation shown under the proposed time.
  final String reason;

  @override
  String toString() => 'FocusBlockSuggestion($slot, score: $score)';
}

/// Result of planning focus time for the next seven days.
///
/// [existingBlocks] counts focus-category occurrences already on the calendar
/// in that window; [suggestions] holds the new blocks that still fit under
/// [targetBlocks].
class FocusSchedulePlan {
  const FocusSchedulePlan({
    required this.suggestions,
    required this.existingBlocks,
    required this.targetBlocks,
  });

  final List<FocusBlockSuggestion> suggestions;
  final int existingBlocks;
  final int targetBlocks;

  /// True when existing focus blocks already meet or exceed the weekly goal.
  bool get isComplete => existingBlocks >= targetBlocks;

  /// How many more blocks the goal still needs, never negative.
  int get remaining => isComplete ? 0 : targetBlocks - existingBlocks;

  bool get hasSuggestions => suggestions.isNotEmpty;
}
