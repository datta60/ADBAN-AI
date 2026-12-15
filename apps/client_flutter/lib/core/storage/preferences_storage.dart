import 'preferences_storage_stub.dart'
    if (dart.library.io) 'preferences_storage_native.dart'
    if (dart.library.js_interop) 'preferences_storage_web.dart';

abstract class PreferencesStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class InMemoryPreferencesStorage implements PreferencesStorage {
  final Map<String, String> _store = <String, String>{};

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async {
    _store[key] = value;
  }
}

PreferencesStorage createPlatformPreferencesStorage() =>
    createDefaultPreferencesStorage();
