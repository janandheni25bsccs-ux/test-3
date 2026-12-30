import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/auth_storage.dart';
import 'data/calendar_storage.dart';
import 'state/auth_controller.dart';
import 'state/calendar_controller.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final authController = AuthController(
    storage: SharedPreferencesAuthStorage(),
  );
  final controller = CalendarController(
    storage: SharedPreferencesCalendarStorage(),
  );
  await Future.wait([authController.load(), controller.load()]);
  final notificationsInitialized = await NotificationServiceImpl.instance
      .initialize();
  if (!notificationsInitialized) {
    debugPrint('CalendarCraft notification initialization failed.');
  }
  final remindersRestored = await NotificationServiceImpl.instance
      .rescheduleAll(controller.events);
  if (!remindersRestored) {
    debugPrint('CalendarCraft reminders could not be restored.');
  }

  runApp(
    CalendarCraftApp(controller: controller, authController: authController),
  );
}
