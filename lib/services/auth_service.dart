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
        AuthFailure('Layanan akun sedang tidak tersedia saat ini.'),
      );
    }

    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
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
      return Failure<PenggunaModel>(
        AuthFailure(_friendlyAuthMessage(e.message), e.statusCode),
      );
    } catch (_) {
      return const Failure<PenggunaModel>(
        AuthFailure('Gagal masuk. Periksa koneksi internet dan coba lagi.'),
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
        AuthFailure('Layanan akun sedang tidak tersedia saat ini.'),
      );
    }

    try {
      final response = await client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: <String, dynamic>{'nama': nama.trim()},
      );
      final user = response.user;
      if (user == null) {
        return const Failure<PenggunaModel>(
          AuthFailure('Pendaftaran gagal. Coba lagi beberapa saat.'),
        );
      }
      if (response.session == null) {
        return const Failure<PenggunaModel>(
          AuthFailure(
            'Akun berhasil dibuat. Periksa kotak masuk emailmu untuk konfirmasi sebelum masuk.',
          ),
        );
      }
      return Success<PenggunaModel>(_mapUser(user));
    } on AuthException catch (e) {
      return Failure<PenggunaModel>(
        AuthFailure(_friendlyAuthMessage(e.message), e.statusCode),
      );
    } catch (_) {
      return const Failure<PenggunaModel>(
        AuthFailure('Gagal mendaftar. Periksa koneksi internet dan coba lagi.'),
      );
    }
  }

  Future<Result<PenggunaModel>> updateProfile({
    required String nama,
    String? kampus,
    String? jurusan,
    String? bio,
  }) async {
    final client = _client;
    if (client == null) {
      return const Failure<PenggunaModel>(
        AuthFailure('Layanan akun sedang tidak tersedia saat ini.'),
      );
    }

    try {
      final response = await client.auth.updateUser(
        UserAttributes(
          data: <String, dynamic>{
            'nama': nama.trim(),
            'kampus': (kampus ?? '').trim(),
            'jurusan': (jurusan ?? '').trim(),
            'bio': (bio ?? '').trim(),
          },
        ),
      );
      final user = response.user;
      if (user == null) {
        return const Failure<PenggunaModel>(
          AuthFailure('Gagal memperbarui profil. Coba lagi.'),
        );
      }
      return Success<PenggunaModel>(_mapUser(user));
    } on AuthException catch (e) {
      return Failure<PenggunaModel>(
        AuthFailure(_friendlyAuthMessage(e.message), e.statusCode),
      );
    } catch (_) {
      return const Failure<PenggunaModel>(
        AuthFailure('Gagal memperbarui profil. Periksa koneksi internetmu.'),
      );
    }
  }

  Future<Result<void>> resetPassword(String email) async {
    final client = _client;
    if (client == null) {
      return const Failure<void>(
        AuthFailure('Layanan akun sedang tidak tersedia saat ini.'),
      );
    }

    try {
      await client.auth.resetPasswordForEmail(email.trim().toLowerCase());
      return const Success<void>(null);
    } on AuthException catch (e) {
      return Failure<void>(
        AuthFailure(_friendlyAuthMessage(e.message), e.statusCode),
      );
    } catch (_) {
      return const Failure<void>(
        AuthFailure('Gagal mengirim tautan atur ulang kata sandi.'),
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
      return Failure<void>(
        AuthFailure(_friendlyAuthMessage(e.message), e.statusCode),
      );
    } catch (_) {
      return const Failure<void>(
        AuthFailure('Gagal keluar dari akun. Coba lagi.'),
      );
    }
  }

  String _friendlyAuthMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Periksa kotak masuk emailmu.';
    }
    if (lower.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah. Coba periksa kembali.';
    }
    if (lower.contains('already registered')) {
      return 'Email ini sudah terdaftar. Silakan langsung masuk.';
    }
    return 'Gagal memproses akun. Periksa koneksi internet dan coba lagi.';
  }

  PenggunaModel _mapUser(User user) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final rawNama = metadata['nama'] as String?;
    final rawKampus = metadata['kampus'] as String?;
    final rawJurusan = metadata['jurusan'] as String?;
    final rawBio = metadata['bio'] as String?;
    final fallbackNama = (user.email ?? 'Mahasiswa').split('@').first;
    return PenggunaModel(
      id: user.id,
      email: user.email ?? '-',
      nama: (rawNama != null && rawNama.trim().isNotEmpty)
          ? rawNama.trim()
          : fallbackNama,
      kampus: (rawKampus != null && rawKampus.trim().isNotEmpty)
          ? rawKampus.trim()
          : null,
      jurusan: (rawJurusan != null && rawJurusan.trim().isNotEmpty)
          ? rawJurusan.trim()
          : null,
      bio: (rawBio != null && rawBio.trim().isNotEmpty) ? rawBio.trim() : null,
      createdAt: DateTime.tryParse(user.createdAt),
    );
  }
}
