import 'package:flutter/foundation.dart';

import '../core/utils/result.dart';
import '../models/kartu_model.dart';
import '../repositories/kartu_repository.dart';
import '../services/location_service.dart';

/// ViewModel untuk membuat, mengubah, dan menghapus kartu kenangan kuliah.
class KartuViewModel extends ChangeNotifier {
  KartuViewModel({
    required KartuRepository repository,
    required LocationService locationService,
  }) : _repository = repository,
       _locationService = locationService;

  final KartuRepository _repository;
  final LocationService _locationService;

  bool _isSaving = false;
  bool _isFetchingLocation = false;
  String? _errorMessage;

  bool get isSaving => _isSaving;
  bool get isFetchingLocation => _isFetchingLocation;
  String? get errorMessage => _errorMessage;

  Future<Result<LokasiHasil>> ambilLokasiSaatIni() async {
    _isFetchingLocation = true;
    _errorMessage = null;
    notifyListeners();

    final result = await _locationService.getCurrentLocation();
    _isFetchingLocation = false;

    if (result is Failure<LokasiHasil>) {
      _errorMessage = result.error.message;
    }
    notifyListeners();
    return result;
  }

  Future<Result<KartuModel>> simpanKartuBaru({
    required String userId,
    required String judul,
    required String catatan,
    required DateTime tanggal,
    required Uint8List fotoBlob,
    double? latitude,
    double? longitude,
    String? lokasiNama,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    final now = DateTime.now();
    final kartu = KartuModel(
      userId: userId,
      judul: judul.trim(),
      catatan: catatan.trim(),
      tanggal: tanggal,
      latitude: latitude,
      longitude: longitude,
      lokasiNama: lokasiNama,
      fotoBlob: fotoBlob,
      isSynced: false,
      createdAt: now,
      updatedAt: now,
    );

    final result = await _repository.simpanKartu(kartu);
    _isSaving = false;

    if (result is Failure<KartuModel>) {
      _errorMessage = result.error.message;
    }
    notifyListeners();
    return result;
  }

  Future<Result<KartuModel>> ubahKartu({
    required KartuModel existing,
    required String judul,
    required String catatan,
    required DateTime tanggal,
    required Uint8List fotoBlob,
    required bool fotoBerubah,
    double? latitude,
    double? longitude,
    String? lokasiNama,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    final updated = existing.copyWith(
      judul: judul.trim(),
      catatan: catatan.trim(),
      tanggal: tanggal,
      fotoBlob: fotoBlob,
      latitude: latitude,
      longitude: longitude,
      lokasiNama: lokasiNama,
    );

    final result = await _repository.ubahKartu(
      updated,
      fotoBerubah: fotoBerubah,
    );
    _isSaving = false;

    if (result is Failure<KartuModel>) {
      _errorMessage = result.error.message;
    }
    notifyListeners();
    return result;
  }

  Future<Result<void>> hapusKartu(KartuModel kartu) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    final result = await _repository.hapusKartu(kartu);
    _isSaving = false;

    if (result is Failure<void>) {
      _errorMessage = result.error.message;
    }
    notifyListeners();
    return result;
  }
}
