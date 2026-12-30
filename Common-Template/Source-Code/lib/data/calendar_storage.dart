import 'package:shared_preferences/shared_preferences.dart';

/// Tiny persistence boundary so the controller can be tested without plugins.
abstract class CalendarStorage {
  Future<String?> read();
  Future<void> write(String data);
}

class SharedPreferencesCalendarStorage implements CalendarStorage {
  SharedPreferencesCalendarStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const String storageKey = 'calendarcraft_state_v1';

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(storageKey);

  @override
  Future<void> write(String data) => _preferences.setString(storageKey, data);
}

class InMemoryCalendarStorage implements CalendarStorage {
  InMemoryCalendarStorage([this.data]);

  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String value) async {
    data = value;
  }
}
