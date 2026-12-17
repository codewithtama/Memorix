import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_env.dart';
import '../core/utils/result.dart';
import '../models/pengguna_model.dart';

/// Layanan autentikasi menggunakan Supabase Auth.
class AuthService {
  const AuthService();

  SupabaseClient? get _client =>
      AppEnv.isSupabaseConfigured ? Supabase.instance.client : null;

  PenggunaModel? get currentUser {
    final user = _client?.auth.currentUser;
    if (user == null) return null;
    return _mapUser(user);
  }

  Stream<PenggunaModel?> authStateChanges() {
    final client = _client;
    if (client == null) {
      return const Stream<PenggunaModel?>.empty();
    }
    return client.auth.onAuthStateChange.map((event) {
      final user = event.session?.user;
      return user == null ? null : _mapUser(user);
    });
  }

  Future<Result<PenggunaModel>> login({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      return const Failure<PenggunaModel>(
        AuthFailure(
          'Konfigurasi Supabase belum diisi. Jalankan dengan --dart-define=SUPABASE_URL dan SUPABASE_ANON_KEY.',
        ),
      );
    }

    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        return const Failure<PenggunaModel>(
          AuthFailure('Gagal masuk. Periksa email dan kata sandi Anda.'),
        );
      }
      return Success<PenggunaModel>(_mapUser(user));
    } on AuthException catch (e) {
      return Failure<PenggunaModel>(AuthFailure(e.message, e.statusCode));
    } catch (e) {
      return Failure<PenggunaModel>(
        AuthFailure('Terjadi kesalahan saat masuk: $e'),
      );
    }
  }

  Future<Result<PenggunaModel>> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      return const Failure<PenggunaModel>(
        AuthFailure(
          'Konfigurasi Supabase belum diisi. Jalankan dengan --dart-define=SUPABASE_URL dan SUPABASE_ANON_KEY.',
        ),
      );
    }

    try {
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
        data: <String, dynamic>{'nama': nama.trim()},
      );
      final user = response.user;
      if (user == null) {
        return const Failure<PenggunaModel>(
          AuthFailure('Registrasi gagal dibuat. Coba lagi beberapa saat.'),
        );
      }
      return Success<PenggunaModel>(_mapUser(user));
    } on AuthException catch (e) {
      return Failure<PenggunaModel>(AuthFailure(e.message, e.statusCode));
    } catch (e) {
      return Failure<PenggunaModel>(
        AuthFailure('Terjadi kesalahan saat registrasi: $e'),
      );
    }
  }

  Future<Result<void>> logout() async {
    final client = _client;
    if (client == null) {
      return const Success<void>(null);
    }
    try {
      await client.auth.signOut();
      return const Success<void>(null);
    } on AuthException catch (e) {
      return Failure<void>(AuthFailure(e.message, e.statusCode));
    } catch (e) {
      return Failure<void>(AuthFailure('Gagal keluar akun: $e'));
    }
  }

  PenggunaModel _mapUser(User user) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final rawNama = metadata['nama'] as String?;
    final fallbackNama = (user.email ?? 'Mahasiswa').split('@').first;
    return PenggunaModel(
      id: user.id,
      email: user.email ?? '-',
      nama: (rawNama != null && rawNama.trim().isNotEmpty)
          ? rawNama.trim()
          : fallbackNama,
      createdAt: DateTime.tryParse(user.createdAt),
    );
  }
}
