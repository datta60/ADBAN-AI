import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/storage/drift/app_database.dart';
import 'package:adban_ai/core/storage/drift/connection/connection_native.dart';
import 'package:adban_ai/core/storage/preferences_storage_native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Strict Language Contract', () {
    test('supports exactly en, bn, and hi', () {
      expect(SupportedLanguage.values.map((e) => e.code).toList(), [
        'en',
        'bn',
        'hi',
      ]);
      expect(SupportedLanguage.fromCode('bn'), SupportedLanguage.bn);
      expect(SupportedLanguage.fromCode('hi'), SupportedLanguage.hi);
      expect(SupportedLanguage.fromCode('fr'), SupportedLanguage.en);
      expect(SupportedLanguage.fromCode(null), SupportedLanguage.en);
    });
  });

  group('Drift AppDatabase Local Storage', () {
    test('persists and reads preferences via Drift SQLite', () async {
      final db = AppDatabase(createMemoryExecutor());
      final storage = DriftPreferencesStorage(db);

      expect(await storage.read('language_code'), isNull);

      await storage.write('language_code', 'bn');
      await storage.write('theme_mode', 'light');

      expect(await storage.read('language_code'), 'bn');
      expect(await storage.read('theme_mode'), 'light');

      await db.close();
    });
  });
}
