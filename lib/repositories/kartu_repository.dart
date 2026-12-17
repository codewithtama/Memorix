import 'dart:typed_data';

import '../core/utils/result.dart';
import '../models/kartu_model.dart';
import '../services/remote_kartu_service.dart';
import '../services/sqlite_service.dart';
import '../services/storage_service.dart';

/// Repository yang menyatukan penyimpanan lokal SQLite (BLOB) dan sinkronisasi Supabase (Postgres + Storage).
class KartuRepository {
  KartuRepository({
    required SqliteService sqliteService,
    required StorageService storageService,
    RemoteKartuService remoteService = const RemoteKartuService(),
  }) : _sqlite = sqliteService,
       _storage = storageService,
       _remote = remoteService;

  final SqliteService _sqlite;
  final StorageService _storage;
  final RemoteKartuService _remote;

  Future<Result<List<KartuModel>>> fetchTimeline(String userId) async {
    try {
      final list = await _sqlite.getAllKartu(userId);
      return Success<List<KartuModel>>(list);
    } catch (e) {
      return Failure<List<KartuModel>>(
        DatabaseFailure('Gagal memuat kartu kenangan: $e'),
      );
    }
  }

  Future<Result<List<KartuModel>>> fetchKenanganTahunLalu(
    String userId, {
    DateTime? referenceDate,
  }) async {
    try {
      final list = await _sqlite.getKenanganTahunLalu(
        userId,
        referenceDate ?? DateTime.now(),
      );
      return Success<List<KartuModel>>(list);
    } catch (e) {
      return Failure<List<KartuModel>>(
        DatabaseFailure('Gagal memeriksa kenangan tahun lalu: $e'),
      );
    }
  }

  Future<Result<KartuModel>> simpanKartu(KartuModel kartu) async {
    try {
      final saved = await _sqlite.insertKartu(kartu);
      if (saved.id == null) {
        return Success<KartuModel>(saved);
      }

      final synced = await _pushKartuKeCloud(saved);
      return Success<KartuModel>(synced ?? saved);
    } catch (e) {
      return Failure<KartuModel>(
        DatabaseFailure('Gagal menyimpan kartu ke SQLite: $e'),
      );
    }
  }

  Future<Result<KartuModel>> ubahKartu(
    KartuModel kartu, {
    required bool fotoBerubah,
  }) async {
    try {
      final updated = kartu.copyWith(
        updatedAt: DateTime.now(),
        isSynced: false,
      );
      await _sqlite.updateKartu(updated);

      if (updated.id != null) {
        final synced = await _pushKartuKeCloud(
          updated,
          uploadFotoBaru: fotoBerubah || (updated.storagePath ?? '').isEmpty,
        );
        if (synced != null) {
          return Success<KartuModel>(synced);
        }
      }

      return Success<KartuModel>(updated);
    } catch (e) {
      return Failure<KartuModel>(
        DatabaseFailure('Gagal memperbarui kartu: $e'),
      );
    }
  }

  Future<Result<void>> hapusKartu(KartuModel kartu) async {
    final id = kartu.id;
    if (id == null) {
      return const Failure<void>(
        ValidationFailure('ID kartu tidak valid untuk dihapus.'),
      );
    }
    try {
      await _sqlite.deleteKartu(id, kartu.userId);
      final path = kartu.storagePath;
      if (path != null && path.isNotEmpty) {
        await _storage.deleteFoto(path);
      }
      final remoteId = kartu.remoteId;
      if (remoteId != null && remoteId.isNotEmpty) {
        await _remote.deleteKartu(remoteId);
      }
      return const Success<void>(null);
    } catch (e) {
      return Failure<void>(DatabaseFailure('Gagal menghapus kartu: $e'));
    }
  }

  /// Menyinkronkan semua kartu lokal yang belum tercadangkan ke Supabase Storage & Postgres.
  Future<Result<int>> sinkronkanTertunda(String userId) async {
    try {
      final semua = await _sqlite.getAllKartu(userId);
      final tertunda = semua.where((k) => !k.isSynced && k.id != null).toList();
      var berhasil = 0;

      for (final kartu in tertunda) {
        final synced = await _pushKartuKeCloud(
          kartu,
          uploadFotoBaru: (kartu.storagePath ?? '').isEmpty,
        );
        if (synced != null) {
          berhasil++;
        } else if (berhasil == 0) {
          return const Failure<int>(
            StorageFailure(
              'Gagal menyinkronkan ke cloud. Pastikan koneksi internet & tabel Supabase siap.',
            ),
          );
        }
      }

      return Success<int>(berhasil);
    } catch (e) {
      return Failure<int>(StorageFailure('Gagal melakukan sinkronisasi: $e'));
    }
  }

  /// Memulihkan kartu dari Supabase Postgres & Storage ke SQLite lokal (jika belum ada).
  Future<Result<int>> pulihkanDariCloud(String userId) async {
    final remoteResult = await _remote.fetchAllKartu(userId);
    if (remoteResult is Failure<List<RemoteKartuRecord>>) {
      return Failure<int>(remoteResult.error);
    }

    final remoteList = (remoteResult as Success<List<RemoteKartuRecord>>).data;
    if (remoteList.isEmpty) {
      return const Success<int>(0);
    }

    try {
      final localList = await _sqlite.getAllKartu(userId);
      final existingRemoteIds = localList
          .map((k) => k.remoteId)
          .whereType<String>()
          .toSet();

      var dipulihkan = 0;
      for (final record in remoteList) {
        if (existingRemoteIds.contains(record.remoteId)) {
          continue;
        }
        final path = record.storagePath;
        if (path == null || path.isEmpty) {
          continue;
        }
        final fotoResult = await _storage.downloadFoto(path);
        if (fotoResult is! Success<Uint8List>) {
          continue;
        }

        await _sqlite.insertKartu(
          KartuModel(
            remoteId: record.remoteId,
            userId: record.userId,
            judul: record.judul,
            catatan: record.catatan,
            tanggal: record.tanggal,
            latitude: record.latitude,
            longitude: record.longitude,
            lokasiNama: record.lokasiNama,
            fotoBlob: fotoResult.data,
            storagePath: path,
            isSynced: true,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
          ),
        );
        dipulihkan++;
      }

      return Success<int>(dipulihkan);
    } catch (e) {
      return Failure<int>(
        DatabaseFailure('Gagal memulihkan kartu ke SQLite: $e'),
      );
    }
  }

  Future<KartuModel?> _pushKartuKeCloud(
    KartuModel kartu, {
    bool uploadFotoBaru = true,
  }) async {
    if (kartu.id == null) return null;

    var storagePath = kartu.storagePath;
    if (uploadFotoBaru || storagePath == null || storagePath.isEmpty) {
      final uploadResult = await _storage.uploadFoto(
        userId: kartu.userId,
        kartuId: kartu.id!,
        bytes: kartu.fotoBlob,
      );
      if (uploadResult is! Success<String>) {
        return null;
      }
      storagePath = uploadResult.data;
    }

    final withStorage = kartu.copyWith(storagePath: storagePath);
    final remoteResult = await _remote.upsertKartu(withStorage);
    if (remoteResult is! Success<String>) {
      return null;
    }

    final remoteId = remoteResult.data;
    await _sqlite.markSynced(
      id: kartu.id!,
      userId: kartu.userId,
      storagePath: storagePath,
      remoteId: remoteId,
    );

    return withStorage.copyWith(remoteId: remoteId, isSynced: true);
  }
}
