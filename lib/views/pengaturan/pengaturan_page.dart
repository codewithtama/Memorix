import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_snackbar.dart';
import '../../core/utils/result.dart';
import '../../services/patch_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/pengaturan_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';

/// Menu 5: Halaman Pengaturan untuk pengingat kenangan, cadangan otomatis, pembaruan, dan keluar akun.
class PengaturanPage extends StatelessWidget {
  const PengaturanPage({super.key});

  Future<void> _sinkronkanSekarang(BuildContext context) async {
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
              ? '$data kenangan berhasil dicadangkan.'
              : 'Semua kenangan sudah tersimpan aman.',
        );
      case Failure<int>(:final error):
        AppSnackBar.show(context, error.message);
    }
  }

  Future<void> _muatUlangKenangan(BuildContext context) async {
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
              ? '$data kenangan berhasil dimuat ulang.'
              : 'Semua kenangan sudah lengkap di perangkat ini.',
        );
      case Failure<int>(:final error):
        AppSnackBar.show(context, error.message);
    }
  }

  Future<void> _periksaPembaruan(BuildContext context) async {
    final result = await context
        .read<PengaturanViewModel>()
        .periksaDanUnduhPatch();
    if (!context.mounted) return;

    final message = switch (result) {
      PatchCheckResult.updatedAndRestartRequired =>
        'Pembaruan baru selesai diunduh. Buka ulang aplikasi untuk menerapkan.',
      PatchCheckResult.restartPending =>
        'Pembaruan sudah siap. Buka ulang aplikasi untuk menerapkan.',
      PatchCheckResult.alreadyUpToDate =>
        'Aplikasi sudah menggunakan versi terbaru.',
      PatchCheckResult.unavailable =>
        'Pembaruan otomatis belum tersedia di mode ini.',
      PatchCheckResult.failed =>
        'Gagal memeriksa pembaruan. Periksa koneksi internetmu.',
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
          'Kenanganmu tetap tersimpan aman. Kamu bisa masuk lagi kapan saja.',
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
                title: const Text('Pengingat kenangan'),
                subtitle: const Text(
                  'Ingatkan kenangan dari tanggal yang sama di tahun lalu',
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
                title: const Text('Coba notifikasi pengingat'),
                subtitle: const Text('Kirim contoh pengingat sekarang'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await pengaturanVm.kirimUjiNotifikasi();
                  if (!context.mounted) return;
                  AppSnackBar.show(context, 'Contoh pengingat dikirim.');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.mark_chat_read_outlined,
                  color: colors.accent,
                ),
                title: const Text('Notifikasi perangkat'),
                subtitle: Text(
                  pengaturanVm.isFirebaseReady
                      ? 'Aktif dan siap menerima pengingat'
                      : 'Belum aktif di perangkat ini',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.cloud_done_outlined, color: colors.accent),
                title: const Text('Cadangan otomatis'),
                subtitle: Text(
                  timelineVm.totalTertunda == 0
                      ? 'Semua kenangan aman tersimpan'
                      : '${timelineVm.totalTertunda} kenangan menunggu cadangan',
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
                    : () => _sinkronkanSekarang(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.cloud_download_outlined,
                  color: colors.accent,
                ),
                title: const Text('Muat ulang kenangan'),
                subtitle: const Text(
                  'Ambil kembali kenangan yang pernah tersimpan',
                ),
                trailing: const Icon(Icons.download_outlined),
                onTap: timelineVm.isSyncing
                    ? null
                    : () => _muatUlangKenangan(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: Icon(Icons.system_update_outlined, color: colors.accent),
            title: const Text('Pembaruan aplikasi'),
            subtitle: Text(
              pengaturanVm.isShorebirdAvailable
                  ? (pengaturanVm.currentPatchNumber != null
                        ? 'Versi terbaru (Pembaruan #${pengaturanVm.currentPatchNumber})'
                        : 'Versi terbaru terpasang')
                  : 'Pembaruan otomatis aktif pada versi rilis',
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
                : () => _periksaPembaruan(context),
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
