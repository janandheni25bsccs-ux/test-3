import 'focus_time.dart';
import 'meeting_slot.dart';

/// How often an event repeats. Recurring events are expanded on the fly.
enum Recurrence { none, daily, weekly, monthly, yearly }

extension RecurrenceX on Recurrence {
  String get label {
    switch (this) {
      case Recurrence.none:
        return 'Does not repeat';
      case Recurrence.daily:
        return 'Every day';
      case Recurrence.weekly:
        return 'Every week';
      case Recurrence.monthly:
        return 'Every month';
      case Recurrence.yearly:
        return 'Every year';
    }
  }

  String get storageKey => name;

  static Recurrence fromKey(String? key) {
    return Recurrence.values.firstWhere(
      (value) => value.name == key,
      orElse: () => Recurrence.none,
    );
  }
}

/// A single event in the calendar. Timed events use local [DateTime] values;
/// all-day events are stored from midnight to the following midnight.
class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.categoryId,
    required this.createdAt,
    required this.updatedAt,
    this.description = '',
    this.location = '',
    this.allDay = false,
    this.recurrence = Recurrence.none,
    this.reminderMinutes,
    this.connectionId,
  });

  final String id;
  final String title;
  final String description;
  final String location;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String categoryId;
  final Recurrence recurrence;

  /// Minutes before the event start. `null` means no reminder.
  final int? reminderMinutes;

  /// Set when the event came from a connected calendar account or feed.
  /// `null` means the event lives in a local CalendarCraft calendar.
  final String? connectionId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isSynced => connectionId != null;

  bool get isRecurring => recurrence != Recurrence.none;

  /// Number of calendar days covered by an all-day event.
  int get allDayCount {
    final a = DateTime(start.year, start.month, start.day);
    final b = DateTime(end.year, end.month, end.day);
    final days = b.difference(a).inDays;
    return days < 1 ? 1 : days;
  }

  CalendarEvent copyWith({
    String? id,
    String? title,
    String? description,
    String? location,
    DateTime? start,
    DateTime? end,
    bool? allDay,
    String? categoryId,
    Recurrence? recurrence,
    int? reminderMinutes,
    bool clearReminder = false,
    String? connectionId,
    bool clearConnectionId = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CalendarEvent(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      start: start ?? this.start,
      end: end ?? this.end,
      allDay: allDay ?? this.allDay,
      categoryId: categoryId ?? this.categoryId,
      recurrence: recurrence ?? this.recurrence,
      reminderMinutes: clearReminder
          ? null
          : (reminderMinutes ?? this.reminderMinutes),
      connectionId: clearConnectionId
          ? null
          : (connectionId ?? this.connectionId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'location': location,
    'start': start.toIso8601String(),
    'end': end.toIso8601String(),
    'allDay': allDay,
    'categoryId': categoryId,
    'recurrence': recurrence.storageKey,
    'reminderMinutes': reminderMinutes,
    'connectionId': connectionId,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    return CalendarEvent(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Untitled event',
      description: json['description'] as String? ?? '',
      location: json['location'] as String? ?? '',
      start: DateTime.parse(json['start'] as String),
      end: DateTime.parse(json['end'] as String),
      allDay: json['allDay'] as bool? ?? false,
      categoryId: json['categoryId'] as String? ?? 'work',
      recurrence: RecurrenceX.fromKey(json['recurrence'] as String?),
      reminderMinutes: json['reminderMinutes'] as int?,
      connectionId: json['connectionId'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// One concrete occurrence of an event, produced by expanding recurrence rules.
class EventOccurrence {
  const EventOccurrence({
    required this.event,
    required this.start,
    required this.end,
  });

  final CalendarEvent event;
  final DateTime start;
  final DateTime end;

  String get key => '${event.id}_${start.microsecondsSinceEpoch}';

  Duration get duration => end.difference(start);

  EventOccurrence copyWith({DateTime? start, DateTime? end}) {
    return EventOccurrence(
      event: event,
      start: start ?? this.start,
      end: end ?? this.end,
    );
  }
}

/// User preferences persisted alongside events.
class CalendarPreferences {
  const CalendarPreferences({
    this.themeModeName = 'system',
    this.viewModeName = 'month',
    this.weekStartsOn = DateTime.monday,
    this.use24Hour = false,
    this.hiddenCategoryIds = const <String>{},
    this.meetingPreferences = const MeetingPreferences(),
    this.focusPreferences = const FocusPreferences(),
  });

  final String themeModeName;
  final String viewModeName;
  final int weekStartsOn;
  final bool use24Hour;
  final Set<String> hiddenCategoryIds;
  final MeetingPreferences meetingPreferences;
  final FocusPreferences focusPreferences;

  CalendarPreferences copyWith({
    String? themeModeName,
    String? viewModeName,
    int? weekStartsOn,
    bool? use24Hour,
    Set<String>? hiddenCategoryIds,
    MeetingPreferences? meetingPreferences,
    FocusPreferences? focusPreferences,
  }) {
    return CalendarPreferences(
      themeModeName: themeModeName ?? this.themeModeName,
      viewModeName: viewModeName ?? this.viewModeName,
      weekStartsOn: weekStartsOn ?? this.weekStartsOn,
      use24Hour: use24Hour ?? this.use24Hour,
      hiddenCategoryIds: hiddenCategoryIds ?? this.hiddenCategoryIds,
      meetingPreferences: meetingPreferences ?? this.meetingPreferences,
      focusPreferences: focusPreferences ?? this.focusPreferences,
    );
  }

  Map<String, dynamic> toJson() => {
    'themeModeName': themeModeName,
    'viewModeName': viewModeName,
    'weekStartsOn': weekStartsOn,
    'use24Hour': use24Hour,
    'hiddenCategoryIds': hiddenCategoryIds.toList(),
    'meetingPreferences': meetingPreferences.toJson(),
    'focusPreferences': focusPreferences.toJson(),
  };

  factory CalendarPreferences.fromJson(Map<String, dynamic> json) {
    final rawMeeting = json['meetingPreferences'];
    final rawFocus = json['focusPreferences'];
    return CalendarPreferences(
      themeModeName: json['themeModeName'] as String? ?? 'system',
      viewModeName: json['viewModeName'] as String? ?? 'month',
      weekStartsOn: json['weekStartsOn'] as int? ?? DateTime.monday,
      use24Hour: json['use24Hour'] as bool? ?? false,
      hiddenCategoryIds: ((json['hiddenCategoryIds'] as List<dynamic>?) ?? [])
          .whereType<String>()
          .toSet(),
      meetingPreferences: rawMeeting is Map
          ? MeetingPreferences.fromJson(Map<String, dynamic>.from(rawMeeting))
          : const MeetingPreferences(),
      focusPreferences: rawFocus is Map
          ? FocusPreferences.fromJson(Map<String, dynamic>.from(rawFocus))
          : const FocusPreferences(),
    );
  }
}
