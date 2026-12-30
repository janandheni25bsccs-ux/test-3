import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/calendar_event.dart';
import 'notification_service.dart';

class NotificationServiceImpl implements NotificationService {
  NotificationServiceImpl._();

  static final NotificationServiceImpl instance =
      NotificationServiceImpl._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  @override
  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      tz_data.initializeTimeZones();
      final timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
      final settings = InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: const WindowsInitializationSettings(
          appName: 'CalendarCraft',
          appUserModelId: 'CalendarCraft.CalendarCraft.CalendarCraft.1',
          guid: 'f5fc17dd-b397-4adc-a685-f30489ca5e22',
        ),
      );
      final initialized = await _plugin.initialize(settings: settings);
      _initialized = initialized ?? false;
      return _initialized;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return true;
    try {
      final android =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final notificationResult =
          await android?.requestNotificationsPermission();
      final exactResult = await android?.requestExactAlarmsPermission();
      return notificationResult != false && exactResult != false;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> scheduleEventReminder(dynamic event) async {
    if (event is! CalendarEvent) return false;
    await cancelEventReminder(event.id);
    final reminderMinutes = event.reminderMinutes;
    if (reminderMinutes == null) return true;
    final scheduled = event.start.subtract(Duration(minutes: reminderMinutes));
    if (!scheduled.isAfter(DateTime.now())) return true;
    if (!await initialize()) return false;
    final zoned = tz.TZDateTime.from(scheduled, tz.local);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'calendarcraft_event_reminders',
        'Event reminders',
        channelDescription: 'Reminders for CalendarCraft events',
        importance: Importance.high,
        priority: Priority.high,
      ),
      windows: const WindowsNotificationDetails(),
    );
    final id = event.id.hashCode & 0x7fffffff;
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: zoned,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        title: 'CalendarCraft reminder',
        body: event.title,
        payload: event.id,
      );
      return true;
    } on Exception {
      try {
        await _plugin.zonedSchedule(
          id: id,
          scheduledDate: zoned,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexact,
          title: 'CalendarCraft reminder',
          body: event.title,
          payload: event.id,
        );
        return true;
      } on Exception {
        return false;
      }
    }
  }

  @override
  Future<bool> cancelEventReminder(String eventId) async {
    if (!await initialize()) return false;
    try {
      await _plugin.cancel(id: eventId.hashCode & 0x7fffffff);
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> rescheduleAll(List<dynamic> events) async {
    if (!await initialize()) return false;
    try {
      await _plugin.cancelAllPendingNotifications();
      for (final event in events) {
        if (event is CalendarEvent && event.reminderMinutes != null) {
          final scheduled = await scheduleEventReminder(event);
          if (!scheduled) return false;
        }
      }
      return true;
    } on Exception {
      return false;
    }
  }
}
