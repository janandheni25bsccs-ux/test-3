export 'notification_service_io.dart'
    if (dart.library.js_interop) 'notification_service_web.dart'
    show NotificationServiceImpl;

abstract class NotificationService {
  Future<bool> initialize();
  Future<bool> requestPermission();
  Future<bool> scheduleEventReminder(dynamic event);
  Future<bool> cancelEventReminder(String eventId);
  Future<bool> rescheduleAll(List<dynamic> events);
}
