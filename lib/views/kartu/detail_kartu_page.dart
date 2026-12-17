import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/result.dart';
import '../../models/kartu_model.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/kartu_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';
import 'buat_kartu_page.dart';

/// Menu 3: Halaman Detail Kartu yang menampilkan isi lengkap beserta aksi ubah dan hapus.
class DetailKartuPage extends StatefulWidget {
  const DetailKartuPage({super.key, required this.kartu});

  final KartuModel kartu;

  @override
  State<DetailKartuPage> createState() => _DetailKartuPageState();
}

class _DetailKartuPageState extends State<DetailKartuPage> {
  late KartuModel _kartu;

  @override
  void initState() {
    super.initState();
    _kartu = widget.kartu;
  }

  Future<void> _bukaEdit() async {
    final updated = await Navigator.of(context).push<KartuModel>(
      MaterialPageRoute<KartuModel>(
        builder: (_) => BuatKartuPage(existingKartu: _kartu),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _kartu = updated;
      });
    }
  }

  Future<void> _konfirmasiHapus() async {
    final colors = context.memorixColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus kartu kenangan?'),
        content: Text(
          'Kartu "${_kartu.judul}" akan dihapus permanen dari penyimpanan lokal dan cadangan cloud.',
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final kartuVm = context.read<KartuViewModel>();
    final timelineVm = context.read<TimelineViewModel>();
    final userId = context.read<AuthViewModel>().currentUser?.id;

    final result = await kartuVm.hapusKartu(_kartu);
    if (!mounted) return;

    switch (result) {
      case Success<void>():
        if (userId != null) {
          await timelineVm.loadTimeline(userId);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kartu kenangan berhasil dihapus.')),
        );
        Navigator.of(context).pop();
      case Failure<void>(:final error):
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final kartuVm = context.watch<KartuViewModel>();
    final tanggalText = DateFormat(
      'EEEE, d MMMM yyyy',
      'id_ID',
    ).format(_kartu.tanggal);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail kartu'),
        actions: <Widget>[
          IconButton(
            onPressed: kartuVm.isSaving ? null : _bukaEdit,
            tooltip: 'Ubah kartu',
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            onPressed: kartuVm.isSaving ? null : _konfirmasiHapus,
            tooltip: 'Hapus kartu',
            icon: Icon(Icons.delete_outline, color: colors.danger),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          Card(
            clipBehavior: Clip.antiAlias,
            child: Image.memory(
              _kartu.fotoBlob,
              fit: BoxFit.cover,
              width: double.infinity,
            ),
          ),
          const SizedBox(height: 18),
          Text(_kartu.judul, style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _InfoChip(
                icon: Icons.calendar_today_outlined,
                label: tanggalText,
              ),
              if (_kartu.lokasiNama != null && _kartu.lokasiNama!.isNotEmpty)
                _InfoChip(
                  icon: Icons.location_on_outlined,
                  label: _kartu.lokasiNama!,
                ),
              _InfoChip(
                icon: _kartu.isSynced
                    ? Icons.cloud_done_outlined
                    : Icons.sd_storage_outlined,
                label: _kartu.isSynced
                    ? 'Tercadangkan di cloud'
                    : 'Tersimpan lokal (SQLite)',
              ),
            ],
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Catatan momen', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(_kartu.catatan, style: textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: kartuVm.isSaving ? null : _bukaEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Ubah kartu'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: colors.danger),
                  onPressed: kartuVm.isSaving ? null : _konfirmasiHapus,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: colors.accent),
          const SizedBox(width: 6),
          Flexible(child: Text(label, style: textTheme.labelMedium)),
        ],
      ),
    );
  }
}
