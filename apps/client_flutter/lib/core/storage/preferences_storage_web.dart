import 'package:web/web.dart' as web;

import 'preferences_storage.dart';

class WebPreferencesStorage implements PreferencesStorage {
  static const String _prefix = 'adban_ai.';

  @override
  Future<String?> read(String key) async {
    return web.window.localStorage.getItem('$_prefix$key');
  }

  @override
  Future<void> write(String key, String value) async {
    web.window.localStorage.setItem('$_prefix$key', value);
  }
}

PreferencesStorage createDefaultPreferencesStorage() => WebPreferencesStorage();
