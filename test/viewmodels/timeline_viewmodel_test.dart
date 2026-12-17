import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uas_dimas/models/kartu_model.dart';
import 'package:uas_dimas/repositories/kartu_repository.dart';
import 'package:uas_dimas/services/sqlite_service.dart';
import 'package:uas_dimas/services/storage_service.dart';
import 'package:uas_dimas/viewmodels/timeline_viewmodel.dart';

void main() {
  sqfliteFfiInit();

  test(
    'TimelineViewModel memuat data dan memfilter berdasarkan pencarian',
    () async {
      final sqlite = SqliteService(
        customOpener: () => databaseFactoryFfi.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(
            version: 1,
            onCreate: SqliteService.createSchema,
          ),
        ),
      );
      final repo = KartuRepository(
        sqliteService: sqlite,
        storageService: const StorageService(),
      );
      final vm = TimelineViewModel(repository: repo);

      final blob = Uint8List.fromList(<int>[1, 2, 3]);
      final now = DateTime(2026, 12, 17);

      await sqlite.insertKartu(
        KartuModel(
          userId: 'u1',
          judul: 'Seminar Nasional',
          catatan: 'Aula UNPAM',
          tanggal: now,
          lokasiNama: 'Pamulang',
          fotoBlob: blob,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await sqlite.insertKartu(
        KartuModel(
          userId: 'u1',
          judul: 'Praktikum Mobile',
          catatan: 'Bikin Flutter',
          tanggal: now,
          lokasiNama: 'Lab 4',
          fotoBlob: blob,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await vm.loadTimeline('u1');
      expect(vm.totalKartu, 2);
      expect(vm.filteredKartu.length, 2);

      vm.setSearchQuery('Seminar');
      expect(vm.filteredKartu.length, 1);
      expect(vm.filteredKartu.first.judul, 'Seminar Nasional');

      await sqlite.close();
    },
  );
}
