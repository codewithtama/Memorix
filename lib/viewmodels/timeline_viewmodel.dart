import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/utils/result.dart';
import '../models/kartu_model.dart';
import '../repositories/kartu_repository.dart';

/// ViewModel untuk mengelola daftar kartu kenangan di Timeline.
class TimelineViewModel extends ChangeNotifier {
  TimelineViewModel({required KartuRepository repository})
    : _repository = repository;

  final KartuRepository _repository;

  List<KartuModel> _allKartu = <KartuModel>[];
  List<KartuModel> _kenanganTahunLalu = <KartuModel>[];
  String _searchQuery = '';
  int? _selectedYear;
  bool _onlyFavorites = false;
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  int? get selectedYear => _selectedYear;
  bool get onlyFavorites => _onlyFavorites;
  List<KartuModel> get kenanganTahunLalu => _kenanganTahunLalu;

  int get totalKartu => _allKartu.length;
  int get totalFoto =>
      _allKartu.fold<int>(0, (sum, kartu) => sum + kartu.fotoCount);
  int get totalLokasiUnik => _allKartu
      .map((k) => k.lokasiNama?.trim() ?? '')
      .where((name) => name.isNotEmpty)
      .toSet()
      .length;
  int get totalTersinkron => _allKartu.where((k) => k.isSynced).length;
  int get totalTertunda => _allKartu.where((k) => !k.isSynced).length;
  KartuModel? get kartuTerbaru => _allKartu.isEmpty ? null : _allKartu.first;

  List<int> get availableYears {
    final years = _allKartu.map((k) => k.tanggal.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return years;
  }

  List<KartuModel> get filteredKartu {
    final query = _searchQuery.trim().toLowerCase();
    return _allKartu.where((kartu) {
      if (_onlyFavorites && !kartu.isFavorite) {
        return false;
      }
      if (_selectedYear != null && kartu.tanggal.year != _selectedYear) {
        return false;
      }
      if (query.isEmpty) return true;
      final matchJudul = kartu.judul.toLowerCase().contains(query);
      final matchCatatan = kartu.catatan.toLowerCase().contains(query);
      final matchLokasi = (kartu.lokasiNama ?? '').toLowerCase().contains(
        query,
      );
      final matchKategori = (kartu.kategori ?? '').toLowerCase().contains(
        query,
      );
      final matchSuasana = (kartu.suasana ?? '').toLowerCase().contains(query);
      return matchJudul ||
          matchCatatan ||
          matchLokasi ||
          matchKategori ||
          matchSuasana;
    }).toList();
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void setSelectedYear(int? year) {
    _selectedYear = year;
    notifyListeners();
  }

  void setOnlyFavorites(bool value) {
    _onlyFavorites = value;
    notifyListeners();
  }

  KartuModel? getRandomKartu() {
    if (_allKartu.isEmpty) return null;
    final index = Random().nextInt(_allKartu.length);
    return _allKartu[index];
  }

  Future<KartuModel?> toggleFavorite(KartuModel kartu) async {
    final result = await _repository.toggleFavorite(kartu);
    if (result is Success<KartuModel>) {
      final updated = result.data;
      final idx = _allKartu.indexWhere((k) => k.id == updated.id);
      if (idx != -1) {
        _allKartu[idx] = updated;
        notifyListeners();
      }
      return updated;
    }
    return null;
  }

  Future<void> loadTimeline(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final timelineResult = await _repository.fetchTimeline(userId);
    final throwbackResult = await _repository.fetchKenanganTahunLalu(userId);

    _isLoading = false;

    switch (timelineResult) {
      case Success<List<KartuModel>>(:final data):
        _allKartu = data;
      case Failure<List<KartuModel>>(:final error):
        _errorMessage = error.message;
    }

    if (throwbackResult is Success<List<KartuModel>>) {
      _kenanganTahunLalu = throwbackResult.data;
    }

    notifyListeners();
  }

  /// Sinkronisasi 2-arah otomatis di latar belakang tanpa mengganggu UI saat offline.
  Future<void> sinkronisasiOtomatis(String userId) async {
    if (_isSyncing) return;
    _isSyncing = true;
    notifyListeners();

    try {
      await _repository.pulihkanDariCloud(userId);
      await _repository.sinkronkanTertunda(userId);
      final timelineResult = await _repository.fetchTimeline(userId);
      if (timelineResult is Success<List<KartuModel>>) {
        _allKartu = timelineResult.data;
      }
      final throwbackResult = await _repository.fetchKenanganTahunLalu(userId);
      if (throwbackResult is Success<List<KartuModel>>) {
        _kenanganTahunLalu = throwbackResult.data;
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<Result<int>> sinkronkanSemua(String userId) async {
    _isSyncing = true;
    notifyListeners();

    final result = await _repository.sinkronkanTertunda(userId);
    _isSyncing = false;

    if (result is Success<int>) {
      await loadTimeline(userId);
    } else {
      notifyListeners();
    }
    return result;
  }

  Future<Result<int>> pulihkanDariCloud(String userId) async {
    _isSyncing = true;
    notifyListeners();

    final result = await _repository.pulihkanDariCloud(userId);
    _isSyncing = false;

    if (result is Success<int>) {
      await loadTimeline(userId);
    } else {
      notifyListeners();
    }
    return result;
  }

  void clear() {
    _allKartu = <KartuModel>[];
    _kenanganTahunLalu = <KartuModel>[];
    _searchQuery = '';
    _selectedYear = null;
    _onlyFavorites = false;
    _errorMessage = null;
    notifyListeners();
  }
}
