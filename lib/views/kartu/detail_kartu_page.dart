import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_snackbar.dart';
import '../../core/utils/result.dart';
import '../../models/kartu_model.dart';
import '../../services/share_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/kartu_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';
import 'buat_kartu_page.dart';
import 'foto_fullscreen_page.dart';

/// Menu 3: Halaman Detail Kartu dengan carousel multi-foto dan aksi ubah/hapus.
class DetailKartuPage extends StatefulWidget {
  const DetailKartuPage({super.key, required this.kartu});

  final KartuModel kartu;

  @override
  State<DetailKartuPage> createState() => _DetailKartuPageState();
}

class _DetailKartuPageState extends State<DetailKartuPage> {
  late KartuModel _kartu;
  late List<Uint8List> _fotoList;
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _kartu = widget.kartu;
    _fotoList = widget.kartu.fotoList.isNotEmpty
        ? List<Uint8List>.from(widget.kartu.fotoList)
        : <Uint8List>[widget.kartu.fotoBlob];

    if (_kartu.fotoCount > _fotoList.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadAllFotos());
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadAllFotos() async {
    if (!mounted) return;
    final loaded = await context.read<KartuViewModel>().muatFotoKartu(_kartu);
    if (!mounted || loaded.isEmpty) return;
    setState(() {
      _fotoList = loaded;
    });
  }

  Future<void> _toggleFavorite() async {
    final updated = await context.read<TimelineViewModel>().toggleFavorite(
      _kartu,
    );
    if (!mounted || updated == null) return;
    setState(() {
      _kartu = updated;
    });
  }

  Future<void> _bagikanKartu() async {
    final result = await const ShareService().bagikanKartu(
      kartu: _kartu,
      fotos: _fotoList,
    );
    if (!mounted) return;
    if (result is Failure<void>) {
      AppSnackBar.show(context, result.error.message);
    }
  }

  Future<void> _bukaEdit() async {
    final updated = await Navigator.of(context).push<KartuModel>(
      MaterialPageRoute<KartuModel>(
        builder: (_) =>
            BuatKartuPage(existingKartu: _kartu.copyWith(fotoList: _fotoList)),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _kartu = updated;
        _fotoList = updated.fotoList.isNotEmpty
            ? updated.fotoList
            : <Uint8List>[updated.fotoBlob];
        _currentPage = 0;
      });
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  Future<void> _konfirmasiHapus() async {
    final colors = context.memorixColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus kenangan?'),
        content: Text(
          _kartu.judul.isNotEmpty
              ? 'Kenangan "${_kartu.judul}" akan dihapus permanen.'
              : 'Kenangan ini akan dihapus permanen.',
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
        AppSnackBar.show(context, 'Kartu kenangan berhasil dihapus.');
        Navigator.of(context).pop();
      case Failure<void>(:final error):
        AppSnackBar.show(context, error.message);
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
            onPressed: kartuVm.isSaving ? null : _toggleFavorite,
            tooltip: _kartu.isFavorite
                ? 'Hapus dari favorit'
                : 'Tandai favorit',
            icon: Icon(
              _kartu.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _kartu.isFavorite ? colors.danger : null,
            ),
          ),
          IconButton(
            onPressed: kartuVm.isSaving ? null : _toggleFavorite,
            tooltip: _kartu.isFavorite
                ? 'Hapus dari favorit'
                : 'Tandai favorit',
            icon: Icon(
              _kartu.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _kartu.isFavorite ? colors.danger : null,
            ),
          ),
          IconButton(
            onPressed: kartuVm.isSaving ? null : _bagikanKartu,
            tooltip: 'Bagikan kenangan',
            icon: const Icon(Icons.share_outlined),
          ),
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
            child: Container(
              color: colors.surface,
              height: 340,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  PageView.builder(
                    controller: _pageController,
                    itemCount: _fotoList.length,
                    onPageChanged: (index) {
                      setState(() => _currentPage = index);
                    },
                    itemBuilder: (context, index) {
                      final image = Image.memory(
                        _fotoList[index],
                        fit: BoxFit.contain,
                        width: double.infinity,
                      );
                      final wrapped = GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => FotoFullscreenPage(
                                fotos: _fotoList,
                                initialIndex: index,
                              ),
                            ),
                          );
                        },
                        child: image,
                      );
                      if (index == 0) {
                        return Hero(
                          tag:
                              'kartu-foto-${_kartu.id ?? _kartu.createdAt.millisecondsSinceEpoch}',
                          child: wrapped,
                        );
                      }
                      return wrapped;
                    },
                  ),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.textPrimary.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.fullscreen,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Layar penuh',
                              style: textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_fotoList.length > 1)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.textPrimary.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_currentPage + 1} / ${_fotoList.length}',
                          style: textTheme.labelMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_fotoList.length > 1) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              height: 58,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _fotoList.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final isActive = index == _currentPage;
                  return InkWell(
                    onTap: () {
                      _pageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      );
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isActive ? colors.accent : colors.border,
                          width: isActive ? 2 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.memory(
                          _fotoList[index],
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (_kartu.judul.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            Text(_kartu.judul, style: textTheme.headlineSmall),
            const SizedBox(height: 8),
          ] else
            const SizedBox(height: 16),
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
              if (_kartu.kategori != null && _kartu.kategori!.isNotEmpty)
                _InfoChip(icon: Icons.label_outline, label: _kartu.kategori!),
              if (_kartu.suasana != null && _kartu.suasana!.isNotEmpty)
                _InfoChip(icon: Icons.mood_outlined, label: _kartu.suasana!),
              if (_kartu.kategori != null && _kartu.kategori!.isNotEmpty)
                _InfoChip(icon: Icons.label_outline, label: _kartu.kategori!),
              if (_kartu.suasana != null && _kartu.suasana!.isNotEmpty)
                _InfoChip(icon: Icons.mood_outlined, label: _kartu.suasana!),
              _InfoChip(
                icon: _kartu.isSynced
                    ? Icons.cloud_done_outlined
                    : Icons.schedule_outlined,
                label: _kartu.isSynced ? 'Tersimpan aman' : 'Menunggu cadangan',
              ),
            ],
          ),
          if (_kartu.catatan.isNotEmpty) ...<Widget>[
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
          ],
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
