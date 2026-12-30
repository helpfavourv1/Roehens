import 'package:roehens/platform/storage/migrations/migration.dart';
import 'package:sqflite/sqflite.dart';

/// Adds the accepted-certificate fingerprint to cameras.
class M003CameraCertPin extends Migration {
  const M003CameraCertPin();

  @override
  int get version => 3;

  @override
  String get name => 'm003_camera_cert_pin';

  @override
  Future<void> up(DatabaseExecutor db) async {
    await db.execute(
      "ALTER TABLE cameras ADD COLUMN cert_pin TEXT NOT NULL DEFAULT ''",
    );
  }
}
