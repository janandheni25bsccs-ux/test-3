/// Duration choices offered by the "Find a time" dialog.
const List<int> meetingDurationOptions = <int>[15, 30, 45, 60];

/// Search-window choices (in calendar days, including today) for meeting slots.
const List<int> meetingSearchWindowOptions = <int>[5, 7, 14];

/// Buffer choices (in minutes) kept clear around existing events.
const List<int> meetingBufferOptions = <int>[0, 15, 30];

/// Broad time-of-day preference used when ranking suggested meeting slots.
enum MeetingTimeOfDay { any, morning, afternoon }

extension MeetingTimeOfDayX on MeetingTimeOfDay {
  String get label {
    switch (this) {
      case MeetingTimeOfDay.any:
        return 'Any time';
      case MeetingTimeOfDay.morning:
        return 'Morning';
      case MeetingTimeOfDay.afternoon:
        return 'Afternoon';
    }
  }

  static MeetingTimeOfDay fromKey(String? key) {
    return MeetingTimeOfDay.values.firstWhere(
      (value) => value.name == key,
      orElse: () => MeetingTimeOfDay.any,
    );
  }
}

/// Saved defaults used by "Find a time" to filter and rank suggested slots.
///
/// These describe a typical meeting rather than a hard calendar rule: the
/// finder opens with them, and every value can still be adjusted for a single
/// search. Stored alongside the rest of the app's saved preferences.
class MeetingPreferences {
  const MeetingPreferences({
    this.durationMinutes = 30,
    this.daysAhead = 7,
    this.dayStartHour = 9,
    this.dayEndHour = 17,
    this.weekdaysOnly = true,
    this.bufferMinutes = 0,
    this.timeOfDay = MeetingTimeOfDay.any,
  });

  static const MeetingPreferences defaults = MeetingPreferences();

  final int durationMinutes;
  final int daysAhead;
  final int dayStartHour;
  final int dayEndHour;
  final bool weekdaysOnly;

  /// Minutes kept clear before and after timed events when finding slots.
  final int bufferMinutes;

  /// Preferred part of the day used when ranking suggestions.
  final MeetingTimeOfDay timeOfDay;

  int get dayStartMinutes => dayStartHour * 60;
  int get dayEndMinutes => dayEndHour * 60;

  MeetingSlotQuery toQuery({
    bool includeLocal = true,
    Set<String> connectionIds = const <String>{},
  }) {
    return MeetingSlotQuery(
      durationMinutes: durationMinutes,
      daysAhead: daysAhead,
      dayStartMinutes: dayStartMinutes,
      dayEndMinutes: dayEndMinutes,
      weekdaysOnly: weekdaysOnly,
      includeLocal: includeLocal,
      connectionIds: connectionIds,
      bufferMinutes: bufferMinutes,
      timeOfDay: timeOfDay,
    );
  }

  MeetingPreferences copyWith({
    int? durationMinutes,
    int? daysAhead,
    int? dayStartHour,
    int? dayEndHour,
    bool? weekdaysOnly,
    int? bufferMinutes,
    MeetingTimeOfDay? timeOfDay,
  }) {
    return MeetingPreferences(
      durationMinutes: durationMinutes ?? this.durationMinutes,
      daysAhead: daysAhead ?? this.daysAhead,
      dayStartHour: dayStartHour ?? this.dayStartHour,
      dayEndHour: dayEndHour ?? this.dayEndHour,
      weekdaysOnly: weekdaysOnly ?? this.weekdaysOnly,
      bufferMinutes: bufferMinutes ?? this.bufferMinutes,
      timeOfDay: timeOfDay ?? this.timeOfDay,
    );
  }

  Map<String, dynamic> toJson() => {
    'durationMinutes': durationMinutes,
    'daysAhead': daysAhead,
    'dayStartHour': dayStartHour,
    'dayEndHour': dayEndHour,
    'weekdaysOnly': weekdaysOnly,
    'bufferMinutes': bufferMinutes,
    'timeOfDay': timeOfDay.name,
  };

  factory MeetingPreferences.fromJson(Map<String, dynamic> json) {
    final duration = _choiceFromJson(
      json['durationMinutes'],
      meetingDurationOptions,
      30,
    );
    final days = _choiceFromJson(
      json['daysAhead'],
      meetingSearchWindowOptions,
      7,
    );
    var startHour = _rangeFromJson(json['dayStartHour'], 6, 21, 9);
    var endHour = _rangeFromJson(json['dayEndHour'], 7, 23, 17);
    if (endHour <= startHour || (endHour - startHour) * 60 < duration) {
      startHour = 9;
      endHour = 17;
    }
    return MeetingPreferences(
      durationMinutes: duration,
      daysAhead: days,
      dayStartHour: startHour,
      dayEndHour: endHour,
      weekdaysOnly: json['weekdaysOnly'] is bool
          ? json['weekdaysOnly'] as bool
          : true,
      bufferMinutes: _choiceFromJson(
        json['bufferMinutes'],
        meetingBufferOptions,
        0,
      ),
      timeOfDay: MeetingTimeOfDayX.fromKey(
        json['timeOfDay'] is String ? json['timeOfDay'] as String : null,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeetingPreferences &&
          other.durationMinutes == durationMinutes &&
          other.daysAhead == daysAhead &&
          other.dayStartHour == dayStartHour &&
          other.dayEndHour == dayEndHour &&
          other.weekdaysOnly == weekdaysOnly &&
          other.bufferMinutes == bufferMinutes &&
          other.timeOfDay == timeOfDay;

  @override
  int get hashCode => Object.hash(
    durationMinutes,
    daysAhead,
    dayStartHour,
    dayEndHour,
    weekdaysOnly,
    bufferMinutes,
    timeOfDay,
  );

  @override
  String toString() =>
      'MeetingPreferences($durationMinutes min, $daysAhead days, '
      '$dayStartHour–$dayEndHour, buffer $bufferMinutes, ${timeOfDay.name})';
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

/// A free time range returned by the meeting-slot search.
class MeetingSlot {
  const MeetingSlot({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);

  DateTime get day => DateTime(start.year, start.month, start.day);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeetingSlot && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'MeetingSlot($start – $end)';
}

/// A clear slot picked and ranked by the automatic meeting-time suggester.
class MeetingSuggestion {
  const MeetingSuggestion({
    required this.slot,
    required this.score,
    required this.reason,
  });

  final MeetingSlot slot;

  /// Ranking score; higher means a better fit for a meeting.
  final int score;

  /// Short explanation shown under the suggested time.
  final String reason;

  @override
  String toString() => 'MeetingSuggestion($slot, score: $score)';
}

/// Rules for finding open meeting slots:
/// a meeting of [durationMinutes] placed inside `[dayStartMinutes,
/// dayEndMinutes)` on each day in the next [daysAhead] calendar days.
class MeetingSlotQuery {
  const MeetingSlotQuery({
    this.durationMinutes = 30,
    this.daysAhead = 7,
    this.dayStartMinutes = 9 * 60,
    this.dayEndMinutes = 17 * 60,
    this.weekdaysOnly = true,
    this.includeLocal = true,
    this.connectionIds = const <String>{},
    this.stepMinutes = 15,
    this.bufferMinutes = 0,
    this.timeOfDay = MeetingTimeOfDay.any,
  });

  final int durationMinutes;

  /// Number of calendar days to scan, starting today (inclusive).
  final int daysAhead;

  /// Minutes from midnight when the searchable day begins.
  final int dayStartMinutes;

  /// Minutes from midnight when the searchable day ends.
  final int dayEndMinutes;

  /// When true, Saturdays and Sundays are skipped.
  final bool weekdaysOnly;

  /// Whether events stored locally in CalendarCraft block a slot.
  final bool includeLocal;

  /// Connected calendars whose events should block a slot.
  final Set<String> connectionIds;

  /// How far apart candidate start times are placed.
  final int stepMinutes;

  /// Minutes kept clear before and after timed busy events. All-day events
  /// block their whole day without adding extra buffer time.
  final int bufferMinutes;

  /// Preferred time of day used when ranking suggestions.
  final MeetingTimeOfDay timeOfDay;

  MeetingSlotQuery copyWith({
    int? durationMinutes,
    int? daysAhead,
    int? dayStartMinutes,
    int? dayEndMinutes,
    bool? weekdaysOnly,
    bool? includeLocal,
    Set<String>? connectionIds,
    int? stepMinutes,
    int? bufferMinutes,
    MeetingTimeOfDay? timeOfDay,
  }) {
    return MeetingSlotQuery(
      durationMinutes: durationMinutes ?? this.durationMinutes,
      daysAhead: daysAhead ?? this.daysAhead,
      dayStartMinutes: dayStartMinutes ?? this.dayStartMinutes,
      dayEndMinutes: dayEndMinutes ?? this.dayEndMinutes,
      weekdaysOnly: weekdaysOnly ?? this.weekdaysOnly,
      includeLocal: includeLocal ?? this.includeLocal,
      connectionIds: connectionIds ?? this.connectionIds,
      stepMinutes: stepMinutes ?? this.stepMinutes,
      bufferMinutes: bufferMinutes ?? this.bufferMinutes,
      timeOfDay: timeOfDay ?? this.timeOfDay,
    );
  }
}
