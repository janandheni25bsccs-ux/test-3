import 'notification_service.dart';

class NotificationServiceImpl implements NotificationService {
  NotificationServiceImpl._();

  static final NotificationServiceImpl instance =
      NotificationServiceImpl._();

  @override
  Future<bool> initialize() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> scheduleEventReminder(dynamic event) async => true;

  @override
  Future<bool> cancelEventReminder(String eventId) async => true;

  @override
  Future<bool> rescheduleAll(List<dynamic> events) async => true;
}
