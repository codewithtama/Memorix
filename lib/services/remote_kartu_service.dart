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
      'id, user_id, judul, catatan, tanggal, latitude, longitude, lokasi_nama, storage_path, storage_paths, created_at, updated_at';

  SupabaseClient? get _client =>
      AppEnv.isSupabaseConfigured ? Supabase.instance.client : null;

  Future<Result<String>> upsertKartu(KartuModel kartu) async {
    final client = _client;
    if (client == null) {
      return const Failure<String>(
        StorageFailure('Supabase belum dikonfigurasi.'),
      );
    }

    final payload = <String, dynamic>{
      if (kartu.remoteId != null) 'id': kartu.remoteId,
      'user_id': kartu.userId,
      'judul': kartu.judul,
      'catatan': kartu.catatan,
      'tanggal': kartu.tanggal.toIso8601String(),
      'latitude': kartu.latitude,
      'longitude': kartu.longitude,
      'lokasi_nama': kartu.lokasiNama,
      'storage_path': kartu.storagePath,
      'storage_paths': kartu.storagePaths,
      'created_at': kartu.createdAt.toIso8601String(),
      'updated_at': kartu.updatedAt.toIso8601String(),
    };

    try {
      final row = await client
          .from(_table)
          .upsert(payload)
          .select('id')
          .single();
      return Success<String>(row['id'] as String);
    } on PostgrestException catch (e) {
      return Failure<String>(StorageFailure(e.message, e.code));
    } catch (e) {
      return Failure<String>(
        StorageFailure('Gagal sinkronisasi metadata kartu: $e'),
      );
    }
  }

  Future<Result<List<RemoteKartuRecord>>> fetchAllKartu(String userId) async {
    final client = _client;
    if (client == null) {
      return const Failure<List<RemoteKartuRecord>>(
        StorageFailure('Supabase belum dikonfigurasi.'),
      );
    }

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
      return Failure<List<RemoteKartuRecord>>(
        StorageFailure(e.message, e.code),
      );
    } catch (e) {
      return Failure<List<RemoteKartuRecord>>(
        StorageFailure('Gagal mengambil data kartu dari cloud: $e'),
      );
    }
  }

  Future<Result<void>> deleteKartu(String remoteId) async {
    final client = _client;
    if (client == null || remoteId.isEmpty) {
      return const Success<void>(null);
    }

    try {
      await client.from(_table).delete().eq('id', remoteId);
      return const Success<void>(null);
    } on PostgrestException catch (e) {
      return Failure<void>(StorageFailure(e.message, e.code));
    } catch (e) {
      return Failure<void>(
        StorageFailure('Gagal menghapus metadata kartu di cloud: $e'),
      );
    }
  }
}
