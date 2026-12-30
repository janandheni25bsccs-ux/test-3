import '../models/calendar_event.dart';

String bookingLinkForEvent(CalendarEvent event) =>
    'calendarcraft://book/${Uri.encodeComponent(event.id)}';
