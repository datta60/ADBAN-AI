import 'drift/app_database.dart';
import 'drift/connection/connection_native.dart';
import 'preferences_storage.dart';

class DriftPreferencesStorage implements PreferencesStorage {
  DriftPreferencesStorage(this._db);

  final AppDatabase _db;

  @override
  Future<String?> read(String key) => _db.readPreference(key);

  @override
  Future<void> write(String key, String value) =>
      _db.writePreference(key, value);
}

PreferencesStorage createDefaultPreferencesStorage() {
  final db = AppDatabase(createPlatformExecutor());
  return DriftPreferencesStorage(db);
}
