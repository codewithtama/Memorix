import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_snackbar.dart';
import '../../core/utils/result.dart';
import '../../services/patch_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/pengaturan_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';

/// Menu 5: Halaman Pengaturan untuk pengingat kenangan, sinkronisasi cloud, dan keluar akun.
class PengaturanPage extends StatelessWidget {
  const PengaturanPage({super.key});

  Future<void> _sinkronkanCloud(BuildContext context) async {
    final userId = context.read<AuthViewModel>().currentUser?.id;
    if (userId == null) return;

    final timelineVm = context.read<TimelineViewModel>();
    final result = await timelineVm.sinkronkanSemua(userId);
    if (!context.mounted) return;

    switch (result) {
      case Success<int>(:final data):
        AppSnackBar.show(
          context,
          data > 0
              ? '$data foto kartu berhasil dicadangkan ke Supabase Storage.'
              : 'Semua kartu sudah tercukupi cadangannya.',
        );
      case Failure<int>(:final error):
        AppSnackBar.show(context, error.message);
    }
  }

  Future<void> _pulihkanDariCloud(BuildContext context) async {
    final userId = context.read<AuthViewModel>().currentUser?.id;
    if (userId == null) return;

    final timelineVm = context.read<TimelineViewModel>();
    final result = await timelineVm.pulihkanDariCloud(userId);
    if (!context.mounted) return;

    switch (result) {
      case Success<int>(:final data):
        AppSnackBar.show(
          context,
          data > 0
              ? '$data kartu kenangan berhasil dipulihkan dari cloud.'
              : 'Tidak ada kartu baru di cloud untuk dipulihkan.',
        );
      case Failure<int>(:final error):
        AppSnackBar.show(context, error.message);
    }
  }

  Future<void> _periksaPatch(BuildContext context) async {
    final result = await context
        .read<PengaturanViewModel>()
        .periksaDanUnduhPatch();
    if (!context.mounted) return;

    final message = switch (result) {
      PatchCheckResult.updatedAndRestartRequired =>
        'Patch baru berhasil diunduh. Tutup dan buka ulang aplikasi untuk menerapkan.',
      PatchCheckResult.restartPending =>
        'Patch sudah siap. Tutup dan buka ulang aplikasi untuk menerapkan.',
      PatchCheckResult.alreadyUpToDate =>
        'Aplikasi sudah menggunakan versi patch terbaru.',
      PatchCheckResult.unavailable =>
        'Mode OTA Shorebird hanya aktif pada build Shorebird release.',
      PatchCheckResult.failed =>
        'Gagal memeriksa patch. Periksa koneksi internet Anda.',
    };
    AppSnackBar.show(context, message);
  }

  Future<void> _konfirmasiLogout(BuildContext context) async {
    final colors = context.memorixColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Memorix?'),
        content: const Text(
          'Kartu yang tersimpan di perangkat tetap aman di SQLite, namun Anda perlu masuk lagi untuk melihatnya.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.danger,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    context.read<TimelineViewModel>().clear();
    await context.read<AuthViewModel>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final pengaturanVm = context.watch<PengaturanViewModel>();
    final timelineVm = context.watch<TimelineViewModel>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        Card(
          child: Column(
            children: <Widget>[
              SwitchListTile(
                value: pengaturanVm.reminderEnabled,
                onChanged: pengaturanVm.setReminderEnabled,
                title: const Text('Pengingat kenangan bulanan'),
                subtitle: const Text(
                  'Ingatkan kartu yang dibuat pada tanggal sama di tahun lalu',
                ),
                secondary: Icon(
                  Icons.notifications_active_outlined,
                  color: colors.accent,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.notifications_outlined,
                  color: colors.accent,
                ),
                title: const Text('Uji notifikasi pengingat'),
                subtitle: const Text('Tampilkan notifikasi lokal sekarang'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await pengaturanVm.kirimUjiNotifikasi();
                  if (!context.mounted) return;
                  AppSnackBar.show(context, 'Notifikasi pengingat dikirim.');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.cloud_queue_outlined, color: colors.accent),
                title: const Text('Status Firebase Cloud Messaging'),
                subtitle: Text(
                  pengaturanVm.isFirebaseReady
                      ? (pengaturanVm.fcmToken ?? 'FCM aktif, token tersedia')
                      : 'FCM menunggu konfigurasi google-services.json',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: pengaturanVm.fcmToken != null
                    ? IconButton(
                        tooltip: 'Salin FCM token',
                        icon: const Icon(Icons.copy_outlined),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: pengaturanVm.fcmToken!),
                          );
                          if (!context.mounted) return;
                          AppSnackBar.show(
                            context,
                            'Token FCM disalin ke clipboard.',
                          );
                        },
                      )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                leading: Icon(
                  Icons.cloud_upload_outlined,
                  color: colors.accent,
                ),
                title: const Text('Cadangkan kartu ke Supabase'),
                subtitle: Text(
                  '${timelineVm.totalTertunda} kartu menunggu sinkronisasi cloud',
                ),
                trailing: timelineVm.isSyncing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                onTap: timelineVm.isSyncing
                    ? null
                    : () => _sinkronkanCloud(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.cloud_download_outlined,
                  color: colors.accent,
                ),
                title: const Text('Pulihkan kartu dari cloud'),
                subtitle: const Text(
                  'Unduh kartu & foto dari Supabase jika belum ada di perangkat',
                ),
                trailing: const Icon(Icons.download_outlined),
                onTap: timelineVm.isSyncing
                    ? null
                    : () => _pulihkanDariCloud(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: Icon(Icons.system_update_outlined, color: colors.accent),
            title: const Text('Pembaruan aplikasi (OTA Patch)'),
            subtitle: Text(
              pengaturanVm.isShorebirdAvailable
                  ? (pengaturanVm.currentPatchNumber != null
                        ? 'Shorebird aktif • Patch #${pengaturanVm.currentPatchNumber}'
                        : 'Shorebird aktif • Versi rilis dasar')
                  : 'Aktif otomatis saat di-build dengan Shorebird release',
            ),
            trailing: pengaturanVm.isCheckingPatch
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onTap: pengaturanVm.isCheckingPatch
                ? null
                : () => _periksaPatch(context),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: colors.danger,
            side: BorderSide(color: colors.danger.withValues(alpha: 0.45)),
          ),
          onPressed: () => _konfirmasiLogout(context),
          icon: const Icon(Icons.logout),
          label: Text(
            'Keluar akun',
            style: textTheme.labelLarge?.copyWith(color: colors.danger),
          ),
        ),
      ],
    );
  }
}
