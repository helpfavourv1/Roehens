import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/models/camera.dart';
import 'package:roehens/platform/storage/database_service.dart';
import 'package:roehens/platform/storage/migrations/m001_initial_schema.dart';
import 'package:roehens/platform/storage/migrations/migration.dart';
import 'package:roehens/platform/storage/migrations/migration_registry.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('a camera saved by the first version survives the upgrade', () async {
    final Directory dir = await Directory.systemTemp.createTemp('roehens_up');
    addTearDown(() => dir.delete(recursive: true));
    final String path = '${dir.path}/r.db';

    final DatabaseService old = DatabaseService(
      factory: databaseFactoryFfi,
      path: path,
      registry: MigrationRegistry(const <Migration>[M001InitialSchema()]),
    );
    await old.open();
    await old.close();

    // Written as the first version wrote it: without the new columns.
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.insert('cameras', <String, Object?>{
      'id': 'a',
      'name': 'Old camera',
      'protocol': 'rtsp',
      'host': 'cam.local',
      'port': 554,
      'main_path': '/s',
      'transport': 'auto',
      'onvif_enabled': 0,
      'sort_index': 0,
      'created_at': 0,
      'updated_at': 0,
    });
    await raw.close();

    final DatabaseService now = DatabaseService(
      factory: databaseFactoryFfi,
      path: path,
    );
    await now.open();
    final Camera camera = (await now.loadCameras()).valueOrNull!.single;
    expect(camera.name, 'Old camera');
    expect(camera.secure, isFalse);
    expect(camera.certPin, isEmpty);
    await now.close();
  });
}
