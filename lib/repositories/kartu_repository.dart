import 'dart:typed_data';

import '../core/utils/result.dart';
import '../models/kartu_model.dart';
import '../services/remote_kartu_service.dart';
import '../services/sqlite_service.dart';
import '../services/storage_service.dart';

/// Repository yang menyatukan penyimpanan lokal SQLite (BLOB multi-foto) dan sinkronisasi Supabase.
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

  Future<Result<List<Uint8List>>> fetchDetailFotos(KartuModel kartu) async {
    if (kartu.id == null) {
      return Success<List<Uint8List>>(
        kartu.fotoList.isNotEmpty
            ? kartu.fotoList
            : <Uint8List>[kartu.fotoBlob],
      );
    }
    try {
      final fotos = await _sqlite.getFotoListByKartuId(kartu.id!);
      return Success<List<Uint8List>>(
        fotos.isNotEmpty ? fotos : <Uint8List>[kartu.fotoBlob],
      );
    } catch (e) {
      return Failure<List<Uint8List>>(
        DatabaseFailure('Gagal memuat daftar foto kartu: $e'),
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

  Future<Result<KartuModel>> simpanKartu(
    KartuModel kartu, {
    List<Uint8List>? fotos,
  }) async {
    try {
      final effectiveFotos = (fotos != null && fotos.isNotEmpty)
          ? fotos
          : (kartu.fotoList.isNotEmpty
                ? kartu.fotoList
                : <Uint8List>[kartu.fotoBlob]);

      final saved = await _sqlite.insertKartuWithPhotos(kartu, effectiveFotos);
      if (saved.id == null) {
        return Success<KartuModel>(saved);
      }

      final syncedResult = await _pushKartuKeCloud(saved);
      if (syncedResult is Success<KartuModel>) {
        return syncedResult;
      }
      return Success<KartuModel>(saved);
    } catch (_) {
      return const Failure<KartuModel>(
        DatabaseFailure('Gagal menyimpan kenangan. Coba lagi.'),
      );
    }
  }

  Future<Result<KartuModel>> ubahKartu(
    KartuModel kartu, {
    required List<Uint8List> fotos,
    required bool fotoBerubah,
  }) async {
    try {
      final effectiveFotos = fotos.isNotEmpty
          ? fotos
          : <Uint8List>[kartu.fotoBlob];
      final updated = kartu.copyWith(
        fotoBlob: effectiveFotos.first,
        fotoList: effectiveFotos,
        fotoCount: effectiveFotos.length,
        updatedAt: DateTime.now(),
        isSynced: false,
      );
      await _sqlite.updateKartuWithPhotos(updated, effectiveFotos);

      if (updated.id != null) {
        final syncedResult = await _pushKartuKeCloud(
          updated,
          uploadFotoBaru: fotoBerubah || (updated.storagePath ?? '').isEmpty,
        );
        if (syncedResult is Success<KartuModel>) {
          return syncedResult;
        }
      }

      return Success<KartuModel>(updated);
    } catch (e) {
      return Failure<KartuModel>(
        DatabaseFailure('Gagal memperbarui kartu: $e'),
      );
    }
  }

  Future<Result<KartuModel>> toggleFavorite(KartuModel kartu) async {
    final id = kartu.id;
    if (id == null) {
      return const Failure<KartuModel>(
        ValidationFailure('Kenangan belum tersimpan.'),
      );
    }
    final nextFav = !kartu.isFavorite;
    try {
      await _sqlite.setFavorite(
        id: id,
        userId: kartu.userId,
        isFavorite: nextFav,
      );
      final updated = kartu.copyWith(isFavorite: nextFav, isSynced: false);
      if (updated.remoteId != null) {
        final res = await _remote.upsertKartu(updated);
        if (res is Success<String> && updated.storagePath != null) {
          await _sqlite.markSynced(
            id: id,
            userId: updated.userId,
            storagePath: updated.storagePath!,
            remoteId: res.data,
          );
          return Success<KartuModel>(updated.copyWith(isSynced: true));
        }
      }
      return Success<KartuModel>(updated);
    } catch (_) {
      return const Failure<KartuModel>(
        DatabaseFailure('Gagal mengubah status favorit.'),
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
      final savedPaths = await _sqlite.getStoragePathsByKartuId(id);
      await _sqlite.deleteKartu(id, kartu.userId);

      final allPaths = <String>{
        ...savedPaths,
        if (kartu.storagePath != null && kartu.storagePath!.isNotEmpty)
          kartu.storagePath!,
      };
      for (final path in allPaths) {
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
        final fotos = await _sqlite.getFotoListByKartuId(kartu.id!);
        final savedPaths = await _sqlite.getStoragePathsByKartuId(kartu.id!);
        final fullKartu = kartu.copyWith(
          fotoList: fotos.isNotEmpty ? fotos : <Uint8List>[kartu.fotoBlob],
          storagePaths: savedPaths.isNotEmpty
              ? savedPaths
              : (kartu.storagePath != null && kartu.storagePath!.isNotEmpty
                    ? <String>[kartu.storagePath!]
                    : const <String>[]),
        );
        final syncedResult = await _pushKartuKeCloud(
          fullKartu,
          uploadFotoBaru:
              (kartu.storagePath ?? '').isEmpty && savedPaths.isEmpty,
        );
        if (syncedResult is Success<KartuModel>) {
          berhasil++;
        } else if (berhasil == 0 && syncedResult is Failure<KartuModel>) {
          return Failure<int>(syncedResult.error);
        }
      }

      return Success<int>(berhasil);
    } catch (e) {
      return Failure<int>(StorageFailure('Gagal melakukan sinkronisasi: $e'));
    }
  }

  /// Memulihkan kartu beserta seluruh fotonya dari Supabase Postgres & Storage ke SQLite lokal.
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

        final paths = record.storagePaths.isNotEmpty
            ? record.storagePaths
            : (record.storagePath != null && record.storagePath!.isNotEmpty
                  ? <String>[record.storagePath!]
                  : <String>[]);
        if (paths.isEmpty) continue;

        final downloadedFotos = <Uint8List>[];
        for (final path in paths) {
          final fotoResult = await _storage.downloadFoto(path);
          if (fotoResult is Success<Uint8List>) {
            downloadedFotos.add(fotoResult.data);
          }
        }
        if (downloadedFotos.isEmpty) continue;

        await _sqlite.insertKartuWithPhotos(
          KartuModel(
            remoteId: record.remoteId,
            userId: record.userId,
            judul: record.judul,
            catatan: record.catatan,
            tanggal: record.tanggal,
            latitude: record.latitude,
            longitude: record.longitude,
            lokasiNama: record.lokasiNama,
            fotoBlob: downloadedFotos.first,
            fotoList: downloadedFotos,
            fotoCount: downloadedFotos.length,
            storagePath: paths.first,
            storagePaths: paths,
            isFavorite: record.isFavorite,
            kategori: record.kategori,
            suasana: record.suasana,
            isSynced: true,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
          ),
          downloadedFotos,
        );
        dipulihkan++;
      }

      return Success<int>(dipulihkan);
    } catch (_) {
      return const Failure<int>(
        DatabaseFailure('Gagal memuat ulang kenangan. Coba lagi.'),
      );
    }
  }

  Future<Result<KartuModel>> _pushKartuKeCloud(
    KartuModel kartu, {
    bool uploadFotoBaru = true,
  }) async {
    if (kartu.id == null) {
      return const Failure<KartuModel>(
        ValidationFailure('Kenangan belum memiliki identitas lokal.'),
      );
    }

    final fotos = kartu.fotoList.isNotEmpty
        ? kartu.fotoList
        : <Uint8List>[kartu.fotoBlob];
    var storagePaths = kartu.storagePaths;

    if (uploadFotoBaru || storagePaths.isEmpty) {
      final uploaded = <String>[];
      for (var i = 0; i < fotos.length; i++) {
        final uploadResult = await _storage.uploadFoto(
          userId: kartu.userId,
          kartuId: kartu.id! * 100 + i,
          bytes: fotos[i],
        );
        if (uploadResult is Failure<String>) {
          return Failure<KartuModel>(uploadResult.error);
        }
        uploaded.add((uploadResult as Success<String>).data);
      }
      storagePaths = uploaded;
    }

    final primaryPath = storagePaths.first;
    final withStorage = kartu.copyWith(
      storagePath: primaryPath,
      storagePaths: storagePaths,
    );
    final remoteResult = await _remote.upsertKartu(withStorage);
    if (remoteResult is Failure<String>) {
      return Failure<KartuModel>(remoteResult.error);
    }

    final remoteId = (remoteResult as Success<String>).data;
    await _sqlite.markSynced(
      id: kartu.id!,
      userId: kartu.userId,
      storagePath: primaryPath,
      storagePaths: storagePaths,
      remoteId: remoteId,
    );

    return Success<KartuModel>(
      withStorage.copyWith(remoteId: remoteId, isSynced: true),
    );
  }
}
