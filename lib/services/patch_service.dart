import 'package:shorebird_code_push/shorebird_code_push.dart';

/// Status hasil pemeriksaan pembaruan OTA patch Shorebird.
enum PatchCheckResult {
  updatedAndRestartRequired,
  alreadyUpToDate,
  restartPending,
  unavailable,
  failed,
}

/// Layanan OTA patch update menggunakan Shorebird Code Push.
class PatchService {
  PatchService({ShorebirdUpdater? updater})
    : _updater = updater ?? ShorebirdUpdater();

  final ShorebirdUpdater _updater;

  bool get isAvailable => _updater.isAvailable;

  Future<int?> getCurrentPatchNumber() async {
    if (!_updater.isAvailable) return null;
    try {
      final patch = await _updater.readCurrentPatch();
      return patch?.number;
    } catch (_) {
      return null;
    }
  }

  Future<PatchCheckResult> checkAndDownloadPatch() async {
    if (!_updater.isAvailable) {
      return PatchCheckResult.unavailable;
    }
    try {
      final status = await _updater.checkForUpdate();
      switch (status) {
        case UpdateStatus.upToDate:
          return PatchCheckResult.alreadyUpToDate;
        case UpdateStatus.restartRequired:
          return PatchCheckResult.restartPending;
        case UpdateStatus.unavailable:
          return PatchCheckResult.unavailable;
        case UpdateStatus.outdated:
          await _updater.update();
          return PatchCheckResult.updatedAndRestartRequired;
      }
    } catch (_) {
      return PatchCheckResult.failed;
    }
  }
}
