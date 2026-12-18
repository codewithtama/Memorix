import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uas_dimas/core/utils/result.dart';
import 'package:uas_dimas/models/pengguna_model.dart';
import 'package:uas_dimas/services/auth_service.dart';
import 'package:uas_dimas/services/avatar_service.dart';
import 'package:uas_dimas/services/fcm_service.dart';
import 'package:uas_dimas/services/patch_service.dart';
import 'package:uas_dimas/viewmodels/auth_viewmodel.dart';
import 'package:uas_dimas/viewmodels/pengaturan_viewmodel.dart';

class _FakeAuthService extends AuthService {
  PenggunaModel? user;
  bool shouldFail = false;

  @override
  PenggunaModel? get currentUser => user;

  @override
  Stream<PenggunaModel?> authStateChanges() =>
      const Stream<PenggunaModel?>.empty();

  @override
  Future<Result<PenggunaModel>> login({
    required String email,
    required String password,
  }) async {
    if (shouldFail) {
      return const Failure<PenggunaModel>(
        AuthFailure('Email atau kata sandi salah.'),
      );
    }
    user = PenggunaModel(id: 'u1', email: email, nama: 'Dimas');
    return Success<PenggunaModel>(user!);
  }

  @override
  Future<Result<PenggunaModel>> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    user = PenggunaModel(id: 'u1', email: email, nama: nama);
    return Success<PenggunaModel>(user!);
  }

  @override
  Future<Result<PenggunaModel>> updateProfile({
    required String nama,
    String? kampus,
    String? jurusan,
    String? bio,
  }) async {
    user = user!.copyWith(
      nama: nama,
      kampus: kampus,
      jurusan: jurusan,
      bio: bio,
    );
    return Success<PenggunaModel>(user!);
  }

  @override
  Future<Result<void>> logout() async {
    user = null;
    return const Success<void>(null);
  }
}

class _FakeAvatarService extends AvatarService {
  final Map<String, Uint8List> store = <String, Uint8List>{};

  @override
  Future<Uint8List?> loadAvatar(String userId) async => store[userId];

  @override
  Future<void> saveAvatar(String userId, Uint8List bytes) async {
    store[userId] = bytes;
  }
}

class _FakePatchService extends PatchService {
  PatchCheckResult nextResult = PatchCheckResult.alreadyUpToDate;
  int? patchNumber;

  @override
  bool get isAvailable => true;

  @override
  Future<int?> getCurrentPatchNumber() async => patchNumber;

  @override
  Future<PatchCheckResult> checkAndDownloadPatch() async => nextResult;
}

void main() {
  test(
    'AuthViewModel mengelola login, gagal login, updateProfile, dan logout',
    () async {
      final authService = _FakeAuthService();
      final avatarService = _FakeAvatarService();
      final vm = AuthViewModel(
        authService: authService,
        avatarService: avatarService,
      );

      authService.shouldFail = true;
      final failOk = await vm.login(email: 'a@b.com', password: 'wrong');
      expect(failOk, isFalse);
      expect(vm.errorMessage, isNotNull);

      authService.shouldFail = false;
      final loginOk = await vm.login(
        email: 'dimas@unpam.ac.id',
        password: 'secret',
      );
      expect(loginOk, isTrue);
      expect(vm.isAuthenticated, isTrue);

      final avatar = Uint8List.fromList(<int>[1, 2, 3]);
      final updateOk = await vm.updateProfile(
        nama: 'Dimas Alfa',
        kampus: 'UNPAM',
        jurusan: 'Sistem Informasi',
        bio: 'Mahasiswa',
        newAvatarBytes: avatar,
      );
      expect(updateOk, isTrue);
      expect(vm.currentUser?.nama, 'Dimas Alfa');
      expect(vm.currentUser?.kampus, 'UNPAM');
      expect(vm.avatarBytes, avatar);

      final logoutOk = await vm.logout();
      expect(logoutOk, isTrue);
      expect(vm.isAuthenticated, isFalse);
      expect(vm.avatarBytes, isNull);
      vm.dispose();
    },
  );

  test(
    'PengaturanViewModel menyimpan toggle pengingat dan mengecek patch',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final patchService = _FakePatchService()
        ..nextResult = PatchCheckResult.updatedAndRestartRequired
        ..patchNumber = 3;
      final vm = PengaturanViewModel(
        fcmService: FcmService(),
        patchService: patchService,
      );

      await vm.loadSettings();
      expect(vm.reminderEnabled, isTrue);
      expect(vm.currentPatchNumber, 3);

      await vm.setReminderEnabled(false);
      expect(vm.reminderEnabled, isFalse);

      final res = await vm.periksaDanUnduhPatch();
      expect(res, PatchCheckResult.updatedAndRestartRequired);
    },
  );
}
