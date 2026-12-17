import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/kartu_model.dart';
import '../services/fcm_service.dart';
import '../services/patch_service.dart';

/// ViewModel untuk pengaturan pengingat kenangan, status FCM, dan OTA patch Shorebird.
class PengaturanViewModel extends ChangeNotifier {
  PengaturanViewModel({
    required FcmService fcmService,
    PatchService? patchService,
  }) : _fcmService = fcmService,
       _patchService = patchService ?? PatchService();

  static const String _reminderKey = 'memorix_reminder_enabled';
  static const String _lastReminderDateKey = 'memorix_last_reminder_date';

  final FcmService _fcmService;
  final PatchService _patchService;

  bool _reminderEnabled = true;
  String? _fcmToken;
  int? _currentPatchNumber;
  bool _isCheckingPatch = false;
  bool _isLoading = false;

  bool get reminderEnabled => _reminderEnabled;
  String? get fcmToken => _fcmToken;
  bool get isFirebaseReady => _fcmService.isFirebaseReady;
  bool get isShorebirdAvailable => _patchService.isAvailable;
  int? get currentPatchNumber => _currentPatchNumber;
  bool get isCheckingPatch => _isCheckingPatch;
  bool get isLoading => _isLoading;

  Future<void> loadSettings() async {
    _isLoading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    _reminderEnabled = prefs.getBool(_reminderKey) ?? true;
    _fcmToken = await _fcmService.getFcmToken();
    _currentPatchNumber = await _patchService.getCurrentPatchNumber();

    _isLoading = false;
    notifyListeners();
  }

  Future<PatchCheckResult> periksaDanUnduhPatch() async {
    _isCheckingPatch = true;
    notifyListeners();

    final result = await _patchService.checkAndDownloadPatch();
    _currentPatchNumber = await _patchService.getCurrentPatchNumber();

    _isCheckingPatch = false;
    notifyListeners();
    return result;
  }

  Future<void> setReminderEnabled(bool enabled) async {
    _reminderEnabled = enabled;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_reminderKey, enabled);
  }

  Future<void> kirimUjiNotifikasi() async {
    await _fcmService.showLocalReminder(
      title: 'Pengingat Kenangan Memorix',
      body: 'Cek kembali kartu kenangan kuliah Anda di hari ini!',
    );
  }

  /// Memicu pengingat lokal otomatis maksimal sekali sehari jika ada kenangan tahun lalu.
  Future<void> checkAndTriggerThrowbackReminder(
    List<KartuModel> kenanganTahunLalu,
  ) async {
    if (!_reminderEnabled || kenanganTahunLalu.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    if (prefs.getString(_lastReminderDateKey) == todayKey) return;

    final first = kenanganTahunLalu.first;
    await _fcmService.showLocalReminder(
      title: 'Kenangan di Tanggal Ini (${first.tanggal.year})',
      body: '${first.judul} — buka Memorix untuk melihat kembali momennya.',
    );
    await prefs.setString(_lastReminderDateKey, todayKey);
  }
}
