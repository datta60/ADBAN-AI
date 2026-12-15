import 'package:drift/drift.dart';

/// Web executor placeholder for Phase 1.
///
/// Phase 1 web persistence uses browser localStorage via [PreferencesStorage]
/// so Flutter Web runs cleanly without requiring external sqlite3.wasm assets
/// until Phase 11 (Cross-Platform Sync).
QueryExecutor createPlatformExecutor() {
  throw UnsupportedError(
    'Web SQLite WASM executor is scheduled for Phase 11; use WebPreferencesStorage in Phase 1.',
  );
}
