import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Native SQLite executor for Windows, macOS, Android, iOS, and Linux.
QueryExecutor createPlatformExecutor() {
  return LazyDatabase(() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbFile = File(p.join(docsDir.path, 'adban_ai_local.sqlite'));
    return NativeDatabase.createInBackground(dbFile);
  });
}

/// Ephemeral in-memory SQLite executor used in unit/widget tests on native VM.
QueryExecutor createMemoryExecutor() {
  return NativeDatabase.memory();
}
