import 'package:shared_preferences/shared_preferences.dart';

/// Persistence boundary for local accounts and the active session.
abstract class AuthStorage {
  Future<String?> read();
  Future<void> write(String data);
}

class SharedPreferencesAuthStorage implements AuthStorage {
  SharedPreferencesAuthStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const String storageKey = 'calendarcraft_auth_v1';

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(storageKey);

  @override
  Future<void> write(String data) => _preferences.setString(storageKey, data);
}

class InMemoryAuthStorage implements AuthStorage {
  InMemoryAuthStorage([this.data]);

  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String value) async {
    data = value;
  }
}
