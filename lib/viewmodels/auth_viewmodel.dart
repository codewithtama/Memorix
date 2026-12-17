import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/result.dart';
import '../models/pengguna_model.dart';
import '../services/auth_service.dart';

/// ViewModel untuk mengelola status autentikasi pengguna melalui Supabase Auth.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({required AuthService authService})
    : _authService = authService {
    _currentUser = _authService.currentUser;
    _authSubscription = _authService.authStateChanges().listen((user) {
      _currentUser = user;
      notifyListeners();
    });
  }

  final AuthService _authService;
  StreamSubscription<PenggunaModel?>? _authSubscription;

  PenggunaModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  PenggunaModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _setLoading(true);
    _errorMessage = null;

    final result = await _authService.login(email: email, password: password);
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

  Future<bool> logout() async {
    _setLoading(true);
    _errorMessage = null;

    final result = await _authService.logout();
    _setLoading(false);

    switch (result) {
      case Success<void>():
        _currentUser = null;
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
