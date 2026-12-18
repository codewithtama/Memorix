import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uas_dimas/core/utils/result.dart';
import 'package:uas_dimas/models/kartu_model.dart';
import 'package:uas_dimas/repositories/kartu_repository.dart';
import 'package:uas_dimas/services/remote_kartu_service.dart';
import 'package:uas_dimas/services/sqlite_service.dart';
import 'package:uas_dimas/services/storage_service.dart';

class _FakeStorageService extends StorageService {
  bool shouldFail = false;
  final Map<String, Uint8List> uploaded = <String, Uint8List>{};
  final List<String> deletedPaths = <String>[];

  @override
  Future<Result<String>> uploadFoto({
    required String userId,
    required int kartuId,
    required Uint8List bytes,
  }) async {
    if (shouldFail) {
      return const Failure<String>(
        StorageFailure('Gagal mencadangkan foto. Periksa koneksi internetmu.'),
      );
    }
    final path = '$userId/kartu_$kartuId.jpg';
    uploaded[path] = bytes;
    return Success<String>(path);
  }

  @override
  Future<Result<Uint8List>> downloadFoto(String storagePath) async {
    final bytes = uploaded[storagePath];
    if (bytes == null) {
      return const Failure<Uint8List>(
        StorageFailure('Gagal mengunduh foto kenangan.'),
      );
    }
    return Success<Uint8List>(bytes);
  }

  @override
  Future<Result<void>> deleteFoto(String storagePath) async {
    deletedPaths.add(storagePath);
    uploaded.remove(storagePath);
    return const Success<void>(null);
  }
}

class _FakeRemoteKartuService extends RemoteKartuService {
  bool shouldFail = false;
  final Map<String, RemoteKartuRecord> records = <String, RemoteKartuRecord>{};
  final List<String> deletedIds = <String>[];
  int _seq = 0;

  @override
  Future<Result<String>> upsertKartu(KartuModel kartu) async {
    if (shouldFail) {
      return const Failure<String>(
        StorageFailure('Gagal menyinkronkan kenangan.'),
      );
    }
    final id = kartu.remoteId ?? 'remote-${++_seq}';
    records[id] = RemoteKartuRecord(
      remoteId: id,
      userId: kartu.userId,
      judul: kartu.judul,
      catatan: kartu.catatan,
      tanggal: kartu.tanggal,
      latitude: kartu.latitude,
      longitude: kartu.longitude,
      lokasiNama: kartu.lokasiNama,
      storagePath: kartu.storagePath,
      storagePaths: kartu.storagePaths,
      isFavorite: kartu.isFavorite,
      kategori: kartu.kategori,
      suasana: kartu.suasana,
      createdAt: kartu.createdAt,
      updatedAt: kartu.updatedAt,
    );
    return Success<String>(id);
  }

  @override
  Future<Result<List<RemoteKartuRecord>>> fetchAllKartu(String userId) async {
    if (shouldFail) {
      return const Failure<List<RemoteKartuRecord>>(
        StorageFailure('Gagal memuat ulang kenangan.'),
      );
    }
    return Success<List<RemoteKartuRecord>>(
      records.values.where((r) => r.userId == userId).toList(),
    );
  }

  @override
  Future<Result<void>> deleteKartu(String remoteId) async {
    deletedIds.add(remoteId);
    records.remove(remoteId);
    return const Success<void>(null);
  }
}

void main() {
  sqfliteFfiInit();

  late SqliteService sqlite;
  late _FakeStorageService storage;
  late _FakeRemoteKartuService remote;
  late KartuRepository repo;

  setUp(() {
    sqlite = SqliteService(
      customOpener: () => databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 4,
          onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: SqliteService.createSchema,
        ),
      ),
    );
    storage = _FakeStorageService();
    remote = _FakeRemoteKartuService();
    repo = KartuRepository(
      sqliteService: sqlite,
      storageService: storage,
      remoteService: remote,
    );
  });

  tearDown(() async {
    await sqlite.close();
  });

  KartuModel sampleKartu({String judul = 'Wisuda'}) {
    final now = DateTime(2026, 12, 18);
    return KartuModel(
      userId: 'user-1',
      judul: judul,
      catatan: 'Momen berharga',
      tanggal: now,
      fotoBlob: Uint8List.fromList(<int>[1, 2, 3]),
      kategori: 'Pencapaian',
      suasana: 'Bangga',
      createdAt: now,
      updatedAt: now,
    );
  }

  test(
    'simpanKartu langsung sinkron ke Storage & Remote saat online',
    () async {
      final foto1 = Uint8List.fromList(<int>[1, 2, 3]);
      final foto2 = Uint8List.fromList(<int>[4, 5, 6]);

      final res = await repo.simpanKartu(
        sampleKartu(),
        fotos: <Uint8List>[foto1, foto2],
      );

      expect(res, isA<Success<KartuModel>>());
      final saved = (res as Success<KartuModel>).data;
      expect(saved.isSynced, isTrue);
      expect(saved.remoteId, isNotNull);
      expect(saved.storagePaths.length, 2);
      expect(storage.uploaded.length, 2);
      expect(remote.records.length, 1);
    },
  );

  test(
    'simpanKartu saat offline tetap tersimpan lokal dan bisa disinkronkan kemudian',
    () async {
      storage.shouldFail = true;
      final offlineRes = await repo.simpanKartu(sampleKartu());
      final offlineSaved = (offlineRes as Success<KartuModel>).data;
      expect(offlineSaved.isSynced, isFalse);

      storage.shouldFail = false;
      final syncRes = await repo.sinkronkanTertunda('user-1');
      expect(syncRes, isA<Success<int>>());
      expect((syncRes as Success<int>).data, 1);

      final after = await sqlite.getKartuById(offlineSaved.id!, 'user-1');
      expect(after?.isSynced, isTrue);
      expect(after?.remoteId, isNotNull);
    },
  );

  test(
    'pulihkanDariCloud mengunduh tanpa duplikasi saat dipanggil 2 kali',
    () async {
      final now = DateTime(2026, 12, 18);
      final bytes = Uint8List.fromList(<int>[9, 8, 7]);
      storage.uploaded['user-1/cloud_1.jpg'] = bytes;
      remote.records['remote-99'] = RemoteKartuRecord(
        remoteId: 'remote-99',
        userId: 'user-1',
        judul: 'Dari Cloud',
        catatan: 'Catatan cloud',
        tanggal: now,
        storagePath: 'user-1/cloud_1.jpg',
        storagePaths: const <String>['user-1/cloud_1.jpg'],
        isFavorite: true,
        kategori: 'Kuliah',
        suasana: 'Senang',
        createdAt: now,
        updatedAt: now,
      );

      final firstPull = await repo.pulihkanDariCloud('user-1');
      expect((firstPull as Success<int>).data, 1);

      final secondPull = await repo.pulihkanDariCloud('user-1');
      expect((secondPull as Success<int>).data, 0);

      final local = await sqlite.getAllKartu('user-1');
      expect(local.length, 1);
      expect(local.first.isFavorite, isTrue);
      expect(local.first.kategori, 'Kuliah');
    },
  );

  test(
    'toggleFavorite & hapusKartu menyinkronkan perubahan ke SQLite dan cloud',
    () async {
      final saved =
          (await repo.simpanKartu(sampleKartu()) as Success<KartuModel>).data;
      final favRes = await repo.toggleFavorite(saved);
      final favKartu = (favRes as Success<KartuModel>).data;
      expect(favKartu.isFavorite, isTrue);
      expect(remote.records[favKartu.remoteId!]?.isFavorite, isTrue);

      final delRes = await repo.hapusKartu(favKartu);
      expect(delRes, isA<Success<void>>());
      expect(await sqlite.getAllKartu('user-1'), isEmpty);
      expect(remote.deletedIds, contains(favKartu.remoteId));
      expect(storage.deletedPaths, isNotEmpty);
    },
  );
}
