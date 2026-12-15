import 'package:drift/drift.dart';

QueryExecutor createPlatformExecutor() {
  throw UnsupportedError(
    'No Drift QueryExecutor available for this platform configuration.',
  );
}
