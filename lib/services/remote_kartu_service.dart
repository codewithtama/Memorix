import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_env.dart';
import '../core/utils/result.dart';
import '../models/kartu_model.dart';

/// DTO metadata kartu dari tabel `public.kartu` di Supabase Postgres.
class RemoteKartuRecord {
  const RemoteKartuRecord({
    required this.remoteId,
    required this.userId,
    required this.judul,
    required this.catatan,
    required this.tanggal,
    this.latitude,
    this.longitude,
    this.lokasiNama,
    this.storagePath,
    this.storagePaths = const <String>[],
    this.isFavorite = false,
    this.kategori,
    this.suasana,
    required this.createdAt,
    required this.updatedAt,
  });

  final String remoteId;
  final String userId;
  final String judul;
  final String catatan;
  final DateTime tanggal;
  final double? latitude;
  final double? longitude;
  final String? lokasiNama;
  final String? storagePath;
  final List<String> storagePaths;
  final bool isFavorite;
  final String? kategori;
  final String? suasana;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory RemoteKartuRecord.fromJson(Map<String, dynamic> json) {
    return RemoteKartuRecord(
      remoteId: json['id'] as String,
      userId: json['user_id'] as String,
      judul: json['judul'] as String,
      catatan: json['catatan'] as String,
      tanggal: DateTime.parse(json['tanggal'] as String),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      lokasiNama: json['lokasi_nama'] as String?,
      storagePath: json['storage_path'] as String?,
      storagePaths:
          (json['storage_paths'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      isFavorite: (json['is_favorite'] as bool?) ?? false,
      kategori: json['kategori'] as String?,
      suasana: json['suasana'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

/// Layanan sinkronisasi metadata kartu dengan tabel `kartu` di Supabase Postgres.
class RemoteKartuService {
  const RemoteKartuService();

  static const String _table = 'kartu';
  static const String _selectColumns =
      'id, user_id, judul, catatan, tanggal, latitude, longitude, lokasi_nama, storage_path, storage_paths, is_favorite, kategori, suasana, created_at, updated_at';
  static const String _coreSelectColumns =
      'id, user_id, judul, catatan, tanggal, latitude, longitude, lokasi_nama, storage_path, created_at, updated_at';

  SupabaseClient? get _client =>
      AppEnv.isSupabaseConfigured ? Supabase.instance.client : null;

  Future<Result<SupabaseClient>> _requireAuthenticatedClient() async {
    final client = _client;
    if (client == null) {
      return const Failure<SupabaseClient>(
        StorageFailure('Layanan cadangan belum siap.'),
      );
    }
    final session = client.auth.currentSession;
    if (session == null) {
      return const Failure<SupabaseClient>(
        StorageFailure(
          'Sesi akun berakhir. Silakan keluar lalu masuk kembali.',
        ),
      );
    }
    if (session.isExpired) {
      try {
        await client.auth.refreshSession();
      } catch (_) {
        return const Failure<SupabaseClient>(
          StorageFailure(
            'Sesi akun berakhir. Silakan keluar lalu masuk kembali.',
          ),
        );
      }
    }
    return Success<SupabaseClient>(client);
  }

  bool _isMissingExtendedColumn(PostgrestException e) {
    final msg = e.message.toLowerCase();
    return e.code == 'PGRST204' ||
        e.code == '42703' ||
        msg.contains('storage_paths') ||
        msg.contains('is_favorite') ||
        msg.contains('kategori') ||
        msg.contains('suasana');
  }

  Future<Result<String>> upsertKartu(KartuModel kartu) async {
    final clientResult = await _requireAuthenticatedClient();
    if (clientResult is Failure<SupabaseClient>) {
      return Failure<String>(clientResult.error);
    }
    final client = (clientResult as Success<SupabaseClient>).data;

    final corePayload = <String, dynamic>{
      if (kartu.remoteId != null) 'id': kartu.remoteId,
      'user_id': kartu.userId,
      'judul': kartu.judul,
      'catatan': kartu.catatan,
      'tanggal': kartu.tanggal.toIso8601String(),
      'latitude': kartu.latitude,
      'longitude': kartu.longitude,
      'lokasi_nama': kartu.lokasiNama,
      'storage_path': kartu.storagePath,
      'created_at': kartu.createdAt.toIso8601String(),
      'updated_at': kartu.updatedAt.toIso8601String(),
    };
    final fullPayload = <String, dynamic>{
      ...corePayload,
      'storage_paths': kartu.storagePaths,
      'is_favorite': kartu.isFavorite,
      'kategori': kartu.kategori,
      'suasana': kartu.suasana,
    };

    try {
      final row = await client
          .from(_table)
          .upsert(fullPayload)
          .select('id')
          .single();
      return Success<String>(row['id'] as String);
    } on PostgrestException catch (e) {
      if (_isMissingExtendedColumn(e)) {
        try {
          final row = await client
              .from(_table)
              .upsert(corePayload)
              .select('id')
              .single();
          return Success<String>(row['id'] as String);
        } on PostgrestException catch (fallbackError) {
          return Failure<String>(
            StorageFailure(fallbackError.message, fallbackError.code),
          );
        }
      }
      return Failure<String>(StorageFailure(e.message, e.code));
    } catch (_) {
      return const Failure<String>(
        StorageFailure('Gagal menyinkronkan kenangan.'),
      );
    }
  }

  Future<Result<List<RemoteKartuRecord>>> fetchAllKartu(String userId) async {
    final clientResult = await _requireAuthenticatedClient();
    if (clientResult is Failure<SupabaseClient>) {
      return Failure<List<RemoteKartuRecord>>(clientResult.error);
    }
    final client = (clientResult as Success<SupabaseClient>).data;

    try {
      final rows = await client
          .from(_table)
          .select(_selectColumns)
          .eq('user_id', userId)
          .order('tanggal', ascending: false);

      final records = (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(RemoteKartuRecord.fromJson)
          .toList();
      return Success<List<RemoteKartuRecord>>(records);
    } on PostgrestException catch (e) {
      if (_isMissingExtendedColumn(e)) {
        try {
          final rows = await client
              .from(_table)
              .select(_coreSelectColumns)
              .eq('user_id', userId)
              .order('tanggal', ascending: false);
          final records = (rows as List<dynamic>)
              .cast<Map<String, dynamic>>()
              .map(RemoteKartuRecord.fromJson)
              .toList();
          return Success<List<RemoteKartuRecord>>(records);
        } on PostgrestException catch (fallbackError) {
          return Failure<List<RemoteKartuRecord>>(
            StorageFailure(fallbackError.message, fallbackError.code),
          );
        }
      }
      return Failure<List<RemoteKartuRecord>>(
        StorageFailure(e.message, e.code),
      );
    } catch (_) {
      return const Failure<List<RemoteKartuRecord>>(
        StorageFailure(
          'Gagal memuat ulang kenangan. Periksa koneksi internetmu.',
        ),
      );
    }
  }

  Future<Result<void>> deleteKartu(String remoteId) async {
    if (remoteId.isEmpty) {
      return const Success<void>(null);
    }
    final clientResult = await _requireAuthenticatedClient();
    if (clientResult is Failure<SupabaseClient>) {
      return Failure<void>(clientResult.error);
    }
    final client = (clientResult as Success<SupabaseClient>).data;

    try {
      await client.from(_table).delete().eq('id', remoteId);
      return const Success<void>(null);
    } on PostgrestException catch (e) {
      return Failure<void>(StorageFailure(e.message, e.code));
    } catch (_) {
      return const Failure<void>(
        StorageFailure('Gagal menghapus cadangan kenangan.'),
      );
    }
  }
}
