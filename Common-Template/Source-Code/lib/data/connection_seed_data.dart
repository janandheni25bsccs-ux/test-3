import '../models/calendar_connection.dart';
import '../models/calendar_event.dart';
import '../utils/calendar_utils.dart';

/// Sample events added when a calendar is connected. The app is local-first,
/// so each connection gets a small, believable schedule around today that the
/// user can edit, delete or hide like any other event.
List<CalendarEvent> buildConnectionEvents({
  required CalendarConnection connection,
  required DateTime now,
}) {
  final today = dateOnly(now);
  final categoryId = connection.provider == CalendarProvider.apple
      ? 'personal'
      : 'work';

  CalendarEvent make(
    String key,
    String title,
    int dayOffset,
    int hour,
    int minute,
    int durationMinutes, {
    String location = '',
  }) {
    final start = DateTime(
      today.year,
      today.month,
      today.day + dayOffset,
      hour,
      minute,
    );
    return CalendarEvent(
      id: '${connection.id}_$key',
      title: title,
      description:
          'Sample event synced from your ${connection.provider.label} connection.',
      location: location,
      start: start,
      end: start.add(Duration(minutes: durationMinutes)),
      categoryId: categoryId,
      connectionId: connection.id,
      createdAt: now,
      updatedAt: now,
    );
  }

  switch (connection.provider) {
    case CalendarProvider.google:
      return [
        make('review', 'Roadmap review', 0, 13, 0, 45, location: 'Google Meet'),
        make(
          'one_on_one',
          '1:1 with Priya',
          1,
          9,
          30,
          30,
          location: 'Google Meet',
        ),
        make('team_lunch', 'Team lunch', 2, 12, 0, 60, location: 'Café Lumen'),
      ];
    case CalendarProvider.outlook:
      return [
        make(
          'client_checkin',
          'Client check-in',
          0,
          14,
          30,
          30,
          location: 'Microsoft Teams',
        ),
        make(
          'pipeline',
          'Pipeline review',
          1,
          11,
          0,
          45,
          location: 'Microsoft Teams',
        ),
        make(
          'weekly_status',
          'Weekly status',
          2,
          15,
          0,
          30,
          location: 'Microsoft Teams',
        ),
      ];
    case CalendarProvider.apple:
      return [
        make('family_dinner', 'Family dinner', 0, 18, 30, 90, location: 'Home'),
        make(
          'dentist',
          'Dentist appointment',
          1,
          8,
          30,
          45,
          location: 'Bright Smile Dental',
        ),
        make(
          'garden_walk',
          'Botanical garden walk',
          2,
          10,
          0,
          120,
          location: 'City Conservatory',
        ),
      ];
    case CalendarProvider.ics:
      return [
        make(
          'meetup',
          'Community meetup',
          0,
          15,
          30,
          60,
          location: 'Library Hall',
        ),
        make(
          'office_hours',
          'Design office hours',
          1,
          13,
          0,
          60,
          location: 'Studio B',
        ),
        make(
          'sprint_planning',
          'Sprint planning',
          2,
          9,
          30,
          45,
          location: 'Huddle room',
        ),
      ];
  }
}
