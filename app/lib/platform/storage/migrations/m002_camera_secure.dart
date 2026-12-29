import 'package:roehens/platform/storage/migrations/migration.dart';
import 'package:sqflite/sqflite.dart';

/// Adds the HTTPS flag to cameras. Saved cameras stay on plain HTTP.
class M002CameraSecure extends Migration {
  const M002CameraSecure();

  @override
  int get version => 2;

  @override
  String get name => 'm002_camera_secure';

  @override
  Future<void> up(DatabaseExecutor db) async {
    await db.execute(
      'ALTER TABLE cameras ADD COLUMN secure INTEGER NOT NULL DEFAULT 0',
    );
  }
}
