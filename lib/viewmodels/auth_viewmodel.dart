import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/result.dart';
import '../models/pengguna_model.dart';
import '../services/auth_service.dart';
import '../services/avatar_service.dart';

/// ViewModel untuk mengelola status autentikasi dan profil pengguna.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required AuthService authService,
    AvatarService avatarService = const AvatarService(),
  }) : _authService = authService,
       _avatarService = avatarService {
    _currentUser = _authService.currentUser;
    if (_currentUser != null) {
      unawaited(loadAvatar());
    }
    _authSubscription = _authService.authStateChanges().listen((user) {
      _currentUser = user;
      if (user != null) {
        unawaited(loadAvatar());
      } else {
        _avatarBytes = null;
      }
      notifyListeners();
    });
  }

  final AuthService _authService;
  final AvatarService _avatarService;
  StreamSubscription<PenggunaModel?>? _authSubscription;

  PenggunaModel? _currentUser;
  Uint8List? _avatarBytes;
  bool _isLoading = false;
  String? _errorMessage;

  PenggunaModel? get currentUser => _currentUser;
  Uint8List? get avatarBytes => _avatarBytes;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> loadAvatar() async {
    final userId = _currentUser?.id;
    if (userId == null) return;
    _avatarBytes = await _avatarService.loadAvatar(userId);
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    _setLoading(true);
    _errorMessage = null;

    final result = await _authService.login(email: email, password: password);
    _setLoading(false);

    switch (result) {
      case Success<PenggunaModel>(:final data):
        _currentUser = data;
        await loadAvatar();
        notifyListeners();
        return true;
      case Failure<PenggunaModel>(:final error):
        _errorMessage = error.message;
        notifyListeners();
        return false;
    }
  }

  Future<bool> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    final result = await _authService.register(
      nama: nama,
      email: email,
      password: password,
    );
    _setLoading(false);

    switch (result) {
      case Success<PenggunaModel>(:final data):
        _currentUser = data;
        notifyListeners();
        return true;
      case Failure<PenggunaModel>(:final error):
        _errorMessage = error.message;
        notifyListeners();
        return false;
    }
  }

  Future<bool> updateProfile({
    required String nama,
    String? kampus,
    String? jurusan,
    String? bio,
    Uint8List? newAvatarBytes,
  }) async {
    final userId = _currentUser?.id;
    if (userId == null) return false;

    _setLoading(true);
    _errorMessage = null;

    if (newAvatarBytes != null) {
      await _avatarService.saveAvatar(userId, newAvatarBytes);
      _avatarBytes = newAvatarBytes;
    }

    final result = await _authService.updateProfile(
      nama: nama,
      kampus: kampus,
      jurusan: jurusan,
      bio: bio,
    );
    _setLoading(false);

    switch (result) {
      case Success<PenggunaModel>(:final data):
        _currentUser = data;
        notifyListeners();
        return true;
      case Failure<PenggunaModel>(:final error):
        _errorMessage = error.message;
        notifyListeners();
        return false;
    }
  }

  Future<bool> resetPassword(String email) async {
    _setLoading(true);
    _errorMessage = null;

    final result = await _authService.resetPassword(email);
    _setLoading(false);

    switch (result) {
      case Success<void>():
        notifyListeners();
        return true;
      case Failure<void>(:final error):
        _errorMessage = error.message;
        notifyListeners();
        return false;
    }
  }

  Future<bool> logout() async {
    _setLoading(true);
    _errorMessage = null;

    final result = await _authService.logout();
    _setLoading(false);

    switch (result) {
      case Success<void>():
        _currentUser = null;
        _avatarBytes = null;
        notifyListeners();
        return true;
      case Failure<void>(:final error):
        _errorMessage = error.message;
        notifyListeners();
        return false;
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
