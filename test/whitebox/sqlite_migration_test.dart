import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uas_dimas/services/sqlite_service.dart';

void main() {
  sqfliteFfiInit();

  test(
    'migrasi SQLite dari v1 ke v4 menjaga data lama dan mengisi kartu_foto',
    () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE ${SqliteService.tableKartu} (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              user_id TEXT NOT NULL,
              judul TEXT NOT NULL,
              catatan TEXT NOT NULL,
              tanggal TEXT NOT NULL,
              latitude REAL,
              longitude REAL,
              lokasi_nama TEXT,
              foto_blob BLOB NOT NULL,
              storage_path TEXT,
              is_synced INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
          },
        ),
      );

      final oldBlob = Uint8List.fromList(<int>[11, 22, 33]);
      final now = DateTime(2025, 10, 1).toIso8601String();
      await db.insert(SqliteService.tableKartu, <String, Object?>{
        'user_id': 'u-legacy',
        'judul': 'Kenangan Lama v1',
        'catatan': 'Masih versi 1',
        'tanggal': now,
        'foto_blob': oldBlob,
        'is_synced': 0,
        'created_at': now,
        'updated_at': now,
      });

      await SqliteService.upgradeSchema(db, 1, 4);

      final sqlite = SqliteService(customOpener: () async => db);
      final list = await sqlite.getAllKartu('u-legacy');
      expect(list.length, 1);
      expect(list.first.judul, 'Kenangan Lama v1');
      expect(list.first.fotoCount, 1);
      expect(list.first.isFavorite, isFalse);

      final fotos = await sqlite.getFotoListByKartuId(list.first.id!);
      expect(fotos.length, 1);
      expect(fotos.first, oldBlob);

      await sqlite.close();
    },
  );
}
