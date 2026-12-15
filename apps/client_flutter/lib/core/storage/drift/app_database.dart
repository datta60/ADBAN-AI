import 'package:drift/drift.dart';

part 'app_database.g.dart';

class AppPreferenceEntries extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class ConversationEntries extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get preview => text()();
  TextColumn get languageCode => text()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MemoryEntries extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()();
  TextColumn get content => text()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get isSensitive => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [AppPreferenceEntries, ConversationEntries, MemoryEntries],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  Future<String?> readPreference(String key) async {
    final row = await (select(appPreferenceEntries)
          ..where((tbl) => tbl.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> writePreference(String key, String value) async {
    await into(appPreferenceEntries).insertOnConflictUpdate(
      AppPreferenceEntriesCompanion.insert(
        key: key,
        value: value,
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
}
