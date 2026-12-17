import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uas_dimas/models/kartu_model.dart';
import 'package:uas_dimas/services/sqlite_service.dart';

void main() {
  sqfliteFfiInit();

  late SqliteService sqlite;

  setUp(() {
    sqlite = SqliteService(
      customOpener: () => databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: SqliteService.createSchema,
        ),
      ),
    );
  });

  tearDown(() async {
    await sqlite.close();
  });

  test('CRUD SQLite menyimpan dan membaca foto BLOB dengan benar', () async {
    final blob = Uint8List.fromList(<int>[1, 2, 3, 4, 5, 255]);
    final now = DateTime(2026, 12, 17);

    final inserted = await sqlite.insertKartu(
      KartuModel(
        userId: 'u1',
        judul: 'Kerja Kelompok',
        catatan: 'Di perpustakaan kampus',
        tanggal: now,
        lokasiNama: 'Viktor, Pamulang',
        fotoBlob: blob,
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(inserted.id, isNotNull);

    final list = await sqlite.getAllKartu('u1');
    expect(list.length, 1);
    expect(list.first.fotoBlob, blob);
    expect(list.first.isSynced, isFalse);

    await sqlite.markSynced(
      id: inserted.id!,
      userId: 'u1',
      storagePath: 'u1/kartu_1.jpg',
    );

    final synced = await sqlite.getKartuById(inserted.id!, 'u1');
    expect(synced?.isSynced, isTrue);
    expect(synced?.storagePath, 'u1/kartu_1.jpg');

    final updatedCount = await sqlite.updateKartu(
      synced!.copyWith(judul: 'Kerja Kelompok Revisi'),
    );
    expect(updatedCount, 1);

    final afterUpdate = await sqlite.getKartuById(inserted.id!, 'u1');
    expect(afterUpdate?.judul, 'Kerja Kelompok Revisi');

    final deletedCount = await sqlite.deleteKartu(inserted.id!, 'u1');
    expect(deletedCount, 1);
    expect(await sqlite.getAllKartu('u1'), isEmpty);
  });

  test(
    'getKenanganTahunLalu mengembalikan kartu tanggal sama di tahun lalu',
    () async {
      final blob = Uint8List.fromList(<int>[10, 20, 30]);
      final lastYear = DateTime(2025, 12, 17);
      final thisYear = DateTime(2026, 12, 17);

      await sqlite.insertKartu(
        KartuModel(
          userId: 'u1',
          judul: 'Momen Tahun Lalu',
          catatan: 'Semester 3',
          tanggal: lastYear,
          fotoBlob: blob,
          createdAt: lastYear,
          updatedAt: lastYear,
        ),
      );

      await sqlite.insertKartu(
        KartuModel(
          userId: 'u1',
          judul: 'Momen Hari Ini',
          catatan: 'Semester 5',
          tanggal: thisYear,
          fotoBlob: blob,
          createdAt: thisYear,
          updatedAt: thisYear,
        ),
      );

      final throwback = await sqlite.getKenanganTahunLalu('u1', thisYear);
      expect(throwback.length, 1);
      expect(throwback.first.judul, 'Momen Tahun Lalu');
    },
  );
}
