import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/calendar_storage.dart';
import '../data/connection_seed_data.dart';
import '../data/seed_data.dart';
import '../models/calendar_category.dart';
import '../models/calendar_connection.dart';
import '../models/calendar_event.dart';
import '../models/calendar_view_mode.dart';
import '../models/focus_time.dart';
import '../models/meeting_slot.dart';
import '../utils/calendar_utils.dart';
import '../utils/focus_schedule_utils.dart';
import '../utils/meeting_slot_utils.dart';

/// A search result pairing an event with the occurrence we should show.
class SearchHit {
  const SearchHit({required this.event, required this.occurrence});

  final CalendarEvent event;
  final EventOccurrence occurrence;
}

/// Single source of truth for calendar data, navigation and preferences.
///
/// The controller is intentionally synchronous for UI mutations and writes to
/// storage in the background. Call [flush] in tests to await pending writes.
class CalendarController extends ChangeNotifier {
  CalendarController({
    required CalendarStorage storage,
    DateTime Function()? clock,
  }) : _store = storage,
       _clock = clock ?? DateTime.now {
    _today = dateOnly(_clock());
    _anchorDate = _today;
    _selectedDate = _today;
  }

  static const int storageVersion = 2;

  final CalendarStorage _store;
  final DateTime Function() _clock;

  late DateTime _today;
  late DateTime _anchorDate;
  late DateTime _selectedDate;

  List<CalendarCategory> _categories = List<CalendarCategory>.of(
    CalendarCategory.defaults,
  );
  List<CalendarEvent> _events = <CalendarEvent>[];
  List<CalendarConnection> _connections = <CalendarConnection>[];
  CalendarViewMode _viewMode = CalendarViewMode.month;
  ThemeMode _themeMode = ThemeMode.system;
  int _weekStartsOn = DateTime.monday;
  bool _use24Hour = false;
  Set<String> _hiddenCategoryIds = <String>{};
  MeetingPreferences _meetingPreferences = const MeetingPreferences();
  FocusPreferences _focusPreferences = const FocusPreferences();
  bool _loaded = false;
  int _idCounter = 0;
  Future<void> _pendingWrite = Future<void>.value();

  // ── Getters ───────────────────────────────────────────────────────────────

  bool get isLoaded => _loaded;
  List<CalendarCategory> get categories => List.unmodifiable(_categories);
  List<CalendarEvent> get events => List.unmodifiable(_events);
  List<CalendarConnection> get connections => List.unmodifiable(_connections);
  CalendarViewMode get viewMode => _viewMode;
  ThemeMode get themeMode => _themeMode;
  int get weekStartsOn => _weekStartsOn;
  bool get use24Hour => _use24Hour;
  Set<String> get hiddenCategoryIds => Set.unmodifiable(_hiddenCategoryIds);
  MeetingPreferences get meetingPreferences => _meetingPreferences;
  FocusPreferences get focusPreferences => _focusPreferences;
  DateTime get today => _today;
  DateTime get anchorDate => _anchorDate;
  DateTime get selectedDate => _selectedDate;
  DateTime now() => _clock();

  CalendarCategory categoryById(String id) {
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return _categories.isNotEmpty
        ? _categories.first
        : CalendarCategory.defaults.first;
  }

  bool isCategoryVisible(String id) => !_hiddenCategoryIds.contains(id);

  int eventCountForCategory(String id) =>
      _events.where((event) => event.categoryId == id).length;

  CalendarConnection? connectionById(String id) {
    for (final connection in _connections) {
      if (connection.id == id) return connection;
    }
    return null;
  }

  CalendarConnection? connectionForEvent(CalendarEvent event) {
    final id = event.connectionId;
    return id == null ? null : connectionById(id);
  }

  /// Accent used in views: a connected calendar's colour wins so events from
  /// different accounts are easy to tell apart in the unified schedule.
  Color colorForEvent(CalendarEvent event) {
    final connection = connectionForEvent(event);
    return connection?.color ?? categoryById(event.categoryId).color;
  }

  IconData iconForEvent(CalendarEvent event) {
    final connection = connectionForEvent(event);
    return connection?.provider.icon ?? categoryById(event.categoryId).icon;
  }

  int eventCountForConnection(String id) =>
      _events.where((event) => event.connectionId == id).length;

  bool isConnectionAccountTaken(
    CalendarProvider provider,
    String account, {
    String? exceptId,
  }) {
    final normalized = account.trim().toLowerCase();
    return _connections.any(
      (connection) =>
          connection.id != exceptId &&
          connection.provider == provider &&
          connection.account.trim().toLowerCase() == normalized,
    );
  }

  bool _isEventAllowedByConnection(CalendarEvent event) {
    final connectionId = event.connectionId;
    if (connectionId == null) return true;
    final connection = connectionById(connectionId);
    // Orphaned references are normalized on load; if one slips through, keep
    // the event visible rather than losing it silently.
    return connection == null || connection.enabled;
  }

  CalendarEvent? eventById(String id) {
    for (final event in _events) {
      if (event.id == id) return event;
    }
    return null;
  }

  /// All occurrences overlapping `[rangeStart, rangeEnd)`, sorted for display.
  List<EventOccurrence> occurrencesForRange(
    DateTime rangeStart,
    DateTime rangeEnd, {
    bool respectCategoryFilters = true,
  }) {
    final result = <EventOccurrence>[];
    for (final event in _events) {
      if (respectCategoryFilters &&
          _hiddenCategoryIds.contains(event.categoryId)) {
        continue;
      }
      if (!_isEventAllowedByConnection(event)) continue;
      result.addAll(expandEvent(event, rangeStart, rangeEnd));
    }
    result.sort(compareOccurrences);
    return result;
  }

  List<EventOccurrence> occurrencesForDay(
    DateTime day, {
    bool respectCategoryFilters = true,
  }) {
    final start = dateOnly(day);
    return occurrencesForRange(
      start,
      addDays(start, 1),
      respectCategoryFilters: respectCategoryFilters,
    );
  }

  List<EventOccurrence> occurrencesForMonth(DateTime month) {
    final start = DateTime(month.year, month.month, 1);
    return occurrencesForRange(start, DateTime(month.year, month.month + 1, 1));
  }

  List<EventOccurrence> occurrencesForWeek(DateTime anchor) {
    final start = startOfWeek(anchor, _weekStartsOn);
    return occurrencesForRange(start, addDays(start, 7));
  }

  List<EventOccurrence> get selectedDateOccurrences =>
      occurrencesForDay(_selectedDate);

  /// Occurrences after [day] (or from today when [day] is in the past).
  List<EventOccurrence> upcomingAfter(DateTime day, {int limit = 3}) {
    final afterSelected = addDays(dateOnly(day), 1);
    final start = afterSelected.isAfter(_today) ? afterSelected : _today;
    final end = DateTime(start.year, start.month, start.day + 90);
    final found = occurrencesForRange(start, end);
    return found.take(limit).toList();
  }

  /// Upcoming occurrences for the agenda view (today onward, 120 days).
  List<EventOccurrence> agendaOccurrences({int days = 120, int limit = 80}) {
    final start = _today;
    final end = DateTime(start.year, start.month, start.day + days);
    return occurrencesForRange(start, end).take(limit).toList();
  }

  /// Upcoming events used by the empty query state in global search.
  List<EventOccurrence> get upNext {
    final start = _today;
    final end = DateTime(start.year, start.month, start.day + 60);
    return occurrencesForRange(start, end).take(4).toList();
  }

  List<SearchHit> search(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final hits = <SearchHit>[];
    for (final event in _events) {
      if (!_isEventAllowedByConnection(event)) continue;
      final categoryName = categoryById(event.categoryId).name.toLowerCase();
      final matches =
          event.title.toLowerCase().contains(needle) ||
          event.location.toLowerCase().contains(needle) ||
          event.description.toLowerCase().contains(needle) ||
          categoryName.contains(needle);
      if (!matches) continue;
      final occurrence =
          nextOccurrenceOf(event, _today) ??
          EventOccurrence(event: event, start: event.start, end: event.end);
      hits.add(SearchHit(event: event, occurrence: occurrence));
    }
    hits.sort((a, b) => a.occurrence.start.compareTo(b.occurrence.start));
    return hits.take(30).toList();
  }

  /// Finds open meeting slots around the events of the selected calendars.
  ///
  /// Unlike the calendar views, this is not affected by hidden categories or
  /// muted connections: [query] explicitly decides which sources are busy, so
  /// the availability answer is always based on real conflicts.
  List<MeetingSlot> findMeetingSlots([
    MeetingSlotQuery query = const MeetingSlotQuery(),
  ]) {
    if (query.daysAhead <= 0) return const <MeetingSlot>[];
    final now = _clock();
    final rangeStart = dateOnly(now);
    final rangeEnd = addDays(rangeStart, query.daysAhead);
    final occurrences = _meetingOccurrences(query, rangeStart, rangeEnd);
    return findAvailableMeetingSlots(
      now: now,
      occurrences: occurrences,
      query: query,
    );
  }

  /// Automatically ranks the best clear meeting slots for [query].
  ///
  /// Returns up to [limit] distinct suggestions, favouring mid-morning and
  /// afternoon times, breathing room around other events, hour/half-hour
  /// starts and sooner days. Uses the same source selection as
  /// [findMeetingSlots], so hidden or muted calendars never affect busy time
  /// unless they are explicitly included in [query].
  List<MeetingSuggestion> suggestedMeetingSlots([
    MeetingSlotQuery query = const MeetingSlotQuery(),
    int limit = 3,
  ]) {
    if (query.daysAhead <= 0 || limit <= 0) {
      return const <MeetingSuggestion>[];
    }
    final now = _clock();
    final rangeStart = dateOnly(now);
    final rangeEnd = addDays(rangeStart, query.daysAhead);
    final occurrences = _meetingOccurrences(query, rangeStart, rangeEnd);
    return suggestMeetingSlots(
      now: now,
      occurrences: occurrences,
      query: query,
      limit: limit,
    );
  }

  /// Plans automatic focus blocks for the next seven days.
  ///
  /// Existing focus events count toward the weekly goal in [preferences]
  /// (or the saved [focusPreferences]). Busy time from every local and
  /// connected calendar is skipped, including muted calendars and hidden
  /// categories, so a suggested block is always genuinely clear.
  FocusSchedulePlan planFocusTime([FocusPreferences? preferences]) {
    final prefs = preferences ?? _focusPreferences;
    final now = _clock();
    final rangeStart = dateOnly(now);
    final rangeEnd = addDays(rangeStart, prefs.toQuery().daysAhead);
    final query = prefs.toQuery().copyWith(
      includeLocal: true,
      connectionIds: _connections.map((connection) => connection.id).toSet(),
    );
    final occurrences = _meetingOccurrences(query, rangeStart, rangeEnd);
    return planFocusSchedule(
      now: now,
      occurrences: occurrences,
      preferences: prefs,
    );
  }

  /// Adds clear focus blocks for [suggestions] to the local Focus calendar.
  ///
  /// Each block gets a deterministic id derived from its start time, so
  /// applying the same suggestion twice is a no-op. Blocks that would start
  /// in the past, clash with an existing event, or clash with another block
  /// added in the same batch are skipped. Returns the events that were added.
  List<CalendarEvent> applyFocusBlocks(
    Iterable<FocusBlockSuggestion> suggestions,
  ) {
    final now = _clock();
    final hasFocusCategory = _categories.any(
      (category) => category.id == focusCategoryId,
    );
    final categoryId = hasFocusCategory
        ? focusCategoryId
        : _categories.first.id;
    final added = <CalendarEvent>[];
    for (final suggestion in suggestions) {
      final slot = suggestion.slot;
      if (!slot.end.isAfter(slot.start)) continue;
      if (slot.start.isBefore(now)) continue;
      final id = focusBlockId(slot.start);
      if (eventById(id) != null) continue;
      final candidate = CalendarEvent(
        id: id,
        title: focusBlockTitle,
        description: focusBlockDescription,
        start: slot.start,
        end: slot.end,
        allDay: false,
        categoryId: categoryId,
        recurrence: Recurrence.none,
        createdAt: now,
        updatedAt: now,
      );
      if (conflictsForEvent(candidate).isNotEmpty) continue;
      _events.add(candidate);
      added.add(candidate);
    }
    if (added.isEmpty) return const <CalendarEvent>[];
    _sortEvents();
    _changed();
    return List<CalendarEvent>.unmodifiable(added);
  }

  List<EventOccurrence> _meetingOccurrences(
    MeetingSlotQuery query,
    DateTime rangeStart,
    DateTime rangeEnd,
  ) {
    final occurrences = <EventOccurrence>[];
    for (final event in _events) {
      final connectionId = event.connectionId;
      if (connectionId == null) {
        if (!query.includeLocal) continue;
      } else if (!query.connectionIds.contains(connectionId)) {
        continue;
      }
      occurrences.addAll(expandEvent(event, rangeStart, rangeEnd));
    }
    return occurrences;
  }

  /// Timed occurrences of other events that overlap [candidate].
  ///
  /// Every stored event counts regardless of category or connection
  /// visibility, because hidden calendars still hold real busy time. All-day
  /// events are ignored and never block a timed event.
  ///
  /// When [candidate] shares an id with a stored event, only conflicts that
  /// did not already exist for that stored event are returned. This lets an
  /// event that is already double-booked (common with seeded synced calendars)
  /// be renamed or otherwise edited without moving it onto anyone new.
  List<EventOccurrence> conflictsForEvent(CalendarEvent candidate) {
    if (candidate.allDay || !candidate.end.isAfter(candidate.start)) {
      return const <EventOccurrence>[];
    }
    final current = _conflictsFor(candidate);
    final previous = eventById(candidate.id);
    if (previous == null ||
        previous.allDay ||
        !previous.end.isAfter(previous.start)) {
      return _sortedOccurrences(current.values);
    }
    final existing = _conflictsFor(previous);
    return _sortedOccurrences([
      for (final entry in current.entries)
        if (!existing.containsKey(entry.key)) entry.value,
    ]);
  }

  /// Maps conflicting occurrence keys (`eventId@occurrenceStart`) to the
  /// other event's occurrence. Recurring events are checked for a year.
  Map<String, EventOccurrence> _conflictsFor(CalendarEvent event) {
    final recurring = event.recurrence != Recurrence.none;
    final windowStart = recurring && event.start.isBefore(_today)
        ? _today
        : dateOnly(event.start);
    final windowEnd = recurring ? addDays(windowStart, 366) : event.end;
    final ownOccurrences = expandEvent(event, windowStart, windowEnd);
    if (ownOccurrences.isEmpty) return const <String, EventOccurrence>{};

    final conflicts = <String, EventOccurrence>{};
    for (final other in _events) {
      if (other.id == event.id) continue;
      if (other.allDay || !other.end.isAfter(other.start)) continue;
      final otherOccurrences = expandEvent(other, windowStart, windowEnd);
      if (otherOccurrences.isEmpty) continue;
      for (final own in ownOccurrences) {
        for (final occurrence in otherOccurrences) {
          if (own.start.isBefore(occurrence.end) &&
              own.end.isAfter(occurrence.start)) {
            conflicts.putIfAbsent(
              '${other.id}@${occurrence.start.microsecondsSinceEpoch}',
              () => occurrence,
            );
          }
        }
      }
    }
    return conflicts;
  }

  List<EventOccurrence> _sortedOccurrences(
    Iterable<EventOccurrence> occurrences,
  ) {
    final sorted = List<EventOccurrence>.of(occurrences);
    sorted.sort(compareOccurrences);
    return sorted;
  }

  // ── Loading & persistence ─────────────────────────────────────────────────

  Future<void> load() async {
    String? raw;
    try {
      raw = await _store.read();
    } catch (_) {
      raw = null;
    }

    if (raw == null || raw.isEmpty) {
      _applySeed();
      _loaded = true;
      notifyListeners();
      await _writeNow();
      return;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected calendar payload');
      }
      _restore(decoded);
      _loaded = true;
      notifyListeners();
    } catch (_) {
      _applySeed();
      _loaded = true;
      notifyListeners();
      await _writeNow();
    }
  }

  void _restore(Map<String, dynamic> data) {
    final categoryList = (data['categories'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CalendarCategory.fromJson)
        .toList();
    final connectionList = (data['connections'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CalendarConnection.fromJson)
        .toList();
    final eventList = (data['events'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CalendarEvent.fromJson)
        .toList();

    if (categoryList.isEmpty) {
      _categories = List<CalendarCategory>.of(CalendarCategory.defaults);
    } else {
      _categories = categoryList;
    }
    _connections = connectionList;

    final validIds = _categories.map((category) => category.id).toSet();
    final connectionIds = _connections
        .map((connection) => connection.id)
        .toSet();
    _events = eventList;
    for (var index = 0; index < _events.length; index++) {
      var event = _events[index];
      if (!validIds.contains(event.categoryId)) {
        event = event.copyWith(categoryId: _categories.first.id);
      }
      if (event.connectionId != null &&
          !connectionIds.contains(event.connectionId)) {
        // Keep events whose connection disappeared as regular local events
        // instead of hiding them forever.
        event = event.copyWith(clearConnectionId: true);
      }
      _events[index] = event;
    }
    _sortEvents();

    final prefs = CalendarPreferences.fromJson(
      Map<String, dynamic>.from(
        data['preferences'] as Map<dynamic, dynamic>? ?? const {},
      ),
    );
    _themeMode = ThemeMode.values.firstWhere(
      (mode) => mode.name == prefs.themeModeName,
      orElse: () => ThemeMode.system,
    );
    _viewMode = CalendarViewModeX.fromName(prefs.viewModeName);
    _weekStartsOn = prefs.weekStartsOn == DateTime.sunday
        ? DateTime.sunday
        : DateTime.monday;
    _use24Hour = prefs.use24Hour;
    _hiddenCategoryIds = prefs.hiddenCategoryIds
        .where(validIds.contains)
        .toSet();
    _meetingPreferences = prefs.meetingPreferences;
    _focusPreferences = prefs.focusPreferences;

    _today = dateOnly(_clock());
    _anchorDate = _today;
    _selectedDate = _today;
  }

  void _applySeed() {
    _today = dateOnly(_clock());
    _anchorDate = _today;
    _selectedDate = _today;
    _viewMode = CalendarViewMode.month;
    _categories = List<CalendarCategory>.of(CalendarCategory.defaults);
    _connections = <CalendarConnection>[];
    _events = buildSeedEvents(_clock());
    _sortEvents();
    _hiddenCategoryIds = <String>{};
  }

  Map<String, dynamic> _encode() {
    return {
      'version': storageVersion,
      'categories': _categories.map((category) => category.toJson()).toList(),
      'connections': _connections
          .map((connection) => connection.toJson())
          .toList(),
      'events': _events.map((event) => event.toJson()).toList(),
      'preferences': CalendarPreferences(
        themeModeName: _themeMode.name,
        viewModeName: _viewMode.name,
        weekStartsOn: _weekStartsOn,
        use24Hour: _use24Hour,
        hiddenCategoryIds: _hiddenCategoryIds,
        meetingPreferences: _meetingPreferences,
        focusPreferences: _focusPreferences,
      ).toJson(),
    };
  }

  Future<void> _writeNow() async {
    try {
      await _store.write(jsonEncode(_encode()));
    } catch (_) {
      // Local persistence is best-effort; the in-memory state stays usable.
    }
  }

  void _schedulePersist() {
    final snapshot = jsonEncode(_encode());
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await _store.write(snapshot);
      } catch (_) {
        // Keep the queue alive even if a write fails.
      }
    });
  }

  /// Completes once every queued write has finished.
  Future<void> flush() => _pendingWrite;

  void _changed({bool persist = true}) {
    if (persist) _schedulePersist();
    notifyListeners();
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  void setViewMode(CalendarViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    if (mode == CalendarViewMode.agenda) {
      _anchorDate = _today;
      _selectedDate = _today;
    } else {
      // Carry the selected day into the new view so switching from a picked
      // weekday in Week view to Day (or to its week/month) keeps context.
      _anchorDate = _selectedDate;
    }
    _changed();
  }

  void selectDate(DateTime date, {bool syncAnchor = false}) {
    final normalized = dateOnly(date);
    if (isSameDay(_selectedDate, normalized) &&
        (!syncAnchor || isSameDay(_anchorDate, normalized))) {
      return;
    }
    _selectedDate = normalized;
    if (syncAnchor) _anchorDate = normalized;
    _changed(persist: false);
  }

  void goToDate(DateTime date) {
    final normalized = dateOnly(date);
    _anchorDate = normalized;
    _selectedDate = normalized;
    _changed(persist: false);
  }

  void goToToday() {
    _today = dateOnly(_clock());
    _anchorDate = _today;
    _selectedDate = _today;
    _changed(persist: false);
  }

  void next() => _shiftPeriod(1);

  void previous() => _shiftPeriod(-1);

  void _shiftPeriod(int direction) {
    switch (_viewMode) {
      case CalendarViewMode.month:
        final anchorMonth = DateTime(_anchorDate.year, _anchorDate.month, 1);
        final selectedMonth = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          1,
        );
        final targetAnchorMonth = addMonths(anchorMonth, direction);
        final targetSelectedMonth = addMonths(selectedMonth, direction);
        _anchorDate = DateTime(
          targetAnchorMonth.year,
          targetAnchorMonth.month,
          math.min(
            _anchorDate.day,
            daysInMonth(targetAnchorMonth.year, targetAnchorMonth.month),
          ),
        );
        _selectedDate = DateTime(
          targetSelectedMonth.year,
          targetSelectedMonth.month,
          math.min(
            _selectedDate.day,
            daysInMonth(targetSelectedMonth.year, targetSelectedMonth.month),
          ),
        );
        break;
      case CalendarViewMode.week:
        final shifted = addDays(_anchorDate, 7 * direction);
        _anchorDate = shifted;
        _selectedDate = shifted;
        break;
      case CalendarViewMode.day:
        final shifted = addDays(_anchorDate, direction);
        _anchorDate = shifted;
        _selectedDate = shifted;
        break;
      case CalendarViewMode.agenda:
        return;
    }
    _changed(persist: false);
  }

  /// Updates the "today" marker if the clock rolled past midnight.
  void refreshToday() {
    final current = dateOnly(_clock());
    if (isSameDay(current, _today)) return;
    _today = current;
    notifyListeners();
  }

  // ── Preferences ───────────────────────────────────────────────────────────

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _changed();
  }

  void toggleColorScheme(bool currentlyDark) {
    setThemeMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }

  void setWeekStartsOn(int weekday) {
    final normalized = weekday == DateTime.sunday
        ? DateTime.sunday
        : DateTime.monday;
    if (_weekStartsOn == normalized) return;
    _weekStartsOn = normalized;
    _changed();
  }

  void setUse24Hour(bool value) {
    if (_use24Hour == value) return;
    _use24Hour = value;
    _changed();
  }

  /// Saves the defaults used by "Find a time". Invalid combinations fall back
  /// to valid ranges (or the built-in defaults), so storage stays clean.
  void setMeetingPreferences(MeetingPreferences preferences) {
    final normalized = MeetingPreferences.fromJson(preferences.toJson());
    if (_meetingPreferences == normalized) return;
    _meetingPreferences = normalized;
    _changed();
  }

  /// Saves the rules used by automatic focus-time scheduling. Invalid
  /// combinations fall back to valid values (or the built-in defaults), so
  /// stored preferences always describe a usable focus week.
  void setFocusPreferences(FocusPreferences preferences) {
    final normalized = FocusPreferences.fromJson(preferences.toJson());
    if (_focusPreferences == normalized) return;
    _focusPreferences = normalized;
    _changed();
  }

  void toggleCategory(String id) {
    if (!_categories.any((category) => category.id == id)) return;
    if (_hiddenCategoryIds.contains(id)) {
      _hiddenCategoryIds.remove(id);
    } else {
      _hiddenCategoryIds.add(id);
    }
    _changed();
  }

  void showAllCategories() {
    if (_hiddenCategoryIds.isEmpty) return;
    _hiddenCategoryIds.clear();
    _changed();
  }

  // ── Event CRUD ────────────────────────────────────────────────────────────

  String newId(String prefix) {
    _idCounter++;
    return '${prefix}_${_clock().microsecondsSinceEpoch}_$_idCounter';
  }

  void addEvent(CalendarEvent event) {
    _events.removeWhere((existing) => existing.id == event.id);
    _events.add(event);
    _sortEvents();
    _changed();
  }

  void updateEvent(CalendarEvent event) {
    final index = _events.indexWhere((existing) => existing.id == event.id);
    if (index == -1) {
      addEvent(event);
      return;
    }
    _events[index] = event;
    _sortEvents();
    _changed();
  }

  void deleteEvent(String id) {
    final before = _events.length;
    _events.removeWhere((event) => event.id == id);
    if (_events.length == before) return;
    _changed();
  }

  void _sortEvents() {
    _events.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  }

  // ── Connected calendars ───────────────────────────────────────────────────

  /// Links a new calendar and adds its sample schedule. Returns `null` when a
  /// required field is blank or the same account is already connected.
  CalendarConnection? connectCalendar({
    required CalendarProvider provider,
    required String name,
    required String account,
    required int colorValue,
  }) {
    final trimmedName = name.trim();
    final trimmedAccount = account.trim();
    if (trimmedName.isEmpty || trimmedAccount.isEmpty) return null;
    if (isConnectionAccountTaken(provider, trimmedAccount)) return null;

    final timestamp = _clock();
    final connection = CalendarConnection(
      id: newId('connection'),
      provider: provider,
      name: trimmedName,
      account: trimmedAccount,
      colorValue: colorValue,
      connectedAt: timestamp,
      lastSyncedAt: timestamp,
    );
    _connections.add(connection);
    _events.addAll(
      buildConnectionEvents(connection: connection, now: timestamp),
    );
    _sortEvents();
    _changed();
    return connection;
  }

  /// Makes every connected calendar visible again.
  void showAllConnections() {
    var changed = false;
    for (var index = 0; index < _connections.length; index++) {
      if (!_connections[index].enabled) {
        _connections[index] = _connections[index].copyWith(enabled: true);
        changed = true;
      }
    }
    if (changed) _changed();
  }

  bool toggleConnection(String id) {
    final index = _connections.indexWhere((connection) => connection.id == id);
    if (index == -1) return false;
    final connection = _connections[index];
    _connections[index] = connection.copyWith(enabled: !connection.enabled);
    _changed();
    return true;
  }

  bool syncConnection(String id) {
    final index = _connections.indexWhere((connection) => connection.id == id);
    if (index == -1) return false;
    _connections[index] = _connections[index].copyWith(lastSyncedAt: _clock());
    _changed();
    return true;
  }

  /// Disconnects a calendar and removes the events imported from it. Returns
  /// the removed events so callers can offer an undo if they want one.
  List<CalendarEvent> disconnectCalendar(String id) {
    final index = _connections.indexWhere((connection) => connection.id == id);
    if (index == -1) return const [];
    final removedEvents = _events
        .where((event) => event.connectionId == id)
        .toList(growable: false);
    _connections.removeAt(index);
    _events.removeWhere((event) => event.connectionId == id);
    _changed();
    return removedEvents;
  }

  // ── Category CRUD ─────────────────────────────────────────────────────────

  bool isCategoryNameTaken(String name, {String? exceptId}) {
    final normalized = name.trim().toLowerCase();
    return _categories.any(
      (category) =>
          category.id != exceptId &&
          category.name.trim().toLowerCase() == normalized,
    );
  }

  bool addCategory({required String name, required int colorValue}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || isCategoryNameTaken(trimmed)) return false;
    _categories = [
      ..._categories,
      CalendarCategory(
        id: newId('calendar'),
        name: trimmed,
        colorValue: colorValue,
      ),
    ];
    _changed();
    return true;
  }

  bool updateCategory(
    String id, {
    required String name,
    required int colorValue,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || isCategoryNameTaken(trimmed, exceptId: id)) {
      return false;
    }
    final index = _categories.indexWhere((category) => category.id == id);
    if (index == -1) return false;
    final updated = List<CalendarCategory>.of(_categories);
    updated[index] = updated[index].copyWith(
      name: trimmed,
      colorValue: colorValue,
    );
    _categories = updated;
    _changed();
    return true;
  }

  bool deleteCategory(String id) {
    if (_categories.length <= 1) return false;
    if (!_categories.any((category) => category.id == id)) return false;

    final remaining = _categories
        .where((category) => category.id != id)
        .toList();
    final fallbackId = remaining.first.id;
    _categories = remaining;
    _hiddenCategoryIds.remove(id);
    _events = _events
        .map(
          (event) => event.categoryId == id
              ? event.copyWith(categoryId: fallbackId)
              : event,
        )
        .toList();
    _changed();
    return true;
  }

  // ── Demo data ─────────────────────────────────────────────────────────────

  void resetDemoData() {
    final keepTheme = _themeMode;
    final keepWeekStart = _weekStartsOn;
    final keepTimeFormat = _use24Hour;
    final keepMeetingPreferences = _meetingPreferences;
    final keepFocusPreferences = _focusPreferences;
    _applySeed();
    _themeMode = keepTheme;
    _weekStartsOn = keepWeekStart;
    _use24Hour = keepTimeFormat;
    _meetingPreferences = keepMeetingPreferences;
    _focusPreferences = keepFocusPreferences;
    _changed();
  }
}
