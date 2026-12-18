import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_env.dart';
import '../core/utils/result.dart';

/// Layanan cadangan dan sinkronisasi foto kartu ke Supabase Storage.
class StorageService {
  const StorageService();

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

  Future<Result<String>> uploadFoto({
    required String userId,
    required int kartuId,
    required Uint8List bytes,
  }) async {
    final clientResult = await _requireAuthenticatedClient();
    if (clientResult is Failure<SupabaseClient>) {
      return Failure<String>(clientResult.error);
    }
    final client = (clientResult as Success<SupabaseClient>).data;

    final filePath =
        '$userId/kartu_${kartuId}_${DateTime.now().millisecondsSinceEpoch}.jpg';

    try {
      await client.storage
          .from(AppEnv.storageBucket)
          .uploadBinary(
            filePath,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: false,
            ),
          );
      return Success<String>(filePath);
    } on StorageException catch (e) {
      return Failure<String>(StorageFailure(e.message, e.statusCode));
    } catch (_) {
      return const Failure<String>(
        StorageFailure('Gagal mencadangkan foto. Periksa koneksi internetmu.'),
      );
    }
  }

  Future<Result<Uint8List>> downloadFoto(String storagePath) async {
    if (storagePath.isEmpty) {
      return const Failure<Uint8List>(
        StorageFailure('Path foto cloud tidak valid.'),
      );
    }
    final clientResult = await _requireAuthenticatedClient();
    if (clientResult is Failure<SupabaseClient>) {
      return Failure<Uint8List>(clientResult.error);
    }
    final client = (clientResult as Success<SupabaseClient>).data;
    try {
      final bytes = await client.storage
          .from(AppEnv.storageBucket)
          .download(storagePath);
      return Success<Uint8List>(bytes);
    } on StorageException catch (e) {
      return Failure<Uint8List>(StorageFailure(e.message, e.statusCode));
    } catch (_) {
      return const Failure<Uint8List>(
        StorageFailure('Gagal mengunduh foto kenangan.'),
      );
    }
  }

  Future<Result<void>> deleteFoto(String storagePath) async {
    if (storagePath.isEmpty) {
      return const Success<void>(null);
    }
    final clientResult = await _requireAuthenticatedClient();
    if (clientResult is Failure<SupabaseClient>) {
      return Failure<void>(clientResult.error);
    }
    final client = (clientResult as Success<SupabaseClient>).data;
    try {
      await client.storage.from(AppEnv.storageBucket).remove(<String>[
        storagePath,
      ]);
      return const Success<void>(null);
    } on StorageException catch (e) {
      return Failure<void>(StorageFailure(e.message, e.statusCode));
    } catch (_) {
      return const Failure<void>(
        StorageFailure('Gagal menghapus cadangan foto.'),
      );
    }
  }
}
