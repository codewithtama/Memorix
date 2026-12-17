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
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  List<KartuModel> get kenanganTahunLalu => _kenanganTahunLalu;

  int get totalKartu => _allKartu.length;
  int get totalTersinkron => _allKartu.where((k) => k.isSynced).length;
  int get totalTertunda => _allKartu.where((k) => !k.isSynced).length;
  KartuModel? get kartuTerbaru => _allKartu.isEmpty ? null : _allKartu.first;

  List<KartuModel> get filteredKartu {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _allKartu;
    return _allKartu.where((kartu) {
      final matchJudul = kartu.judul.toLowerCase().contains(query);
      final matchCatatan = kartu.catatan.toLowerCase().contains(query);
      final matchLokasi = (kartu.lokasiNama ?? '').toLowerCase().contains(
        query,
      );
      return matchJudul || matchCatatan || matchLokasi;
    }).toList();
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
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
    _errorMessage = null;
    notifyListeners();
  }
}
