import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_snackbar.dart';
import '../../core/utils/result.dart';
import '../../models/kartu_model.dart';
import '../../services/location_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/kartu_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';

/// Menu 2: Halaman untuk membuat kartu kenangan baru (multi-foto) atau mengubah kartu yang ada.
class BuatKartuPage extends StatefulWidget {
  const BuatKartuPage({super.key, this.existingKartu, this.onSaved});

  final KartuModel? existingKartu;
  final VoidCallback? onSaved;

  @override
  State<BuatKartuPage> createState() => _BuatKartuPageState();
}

class _BuatKartuPageState extends State<BuatKartuPage> {
  final _formKey = GlobalKey<FormState>();
  final _judulController = TextEditingController();
  final _catatanController = TextEditingController();
  final _picker = ImagePicker();

  final List<Uint8List> _fotoList = <Uint8List>[];
  int _selectedPreviewIndex = 0;
  bool _fotoBerubah = false;
  late DateTime _tanggal;
  double? _latitude;
  double? _longitude;
  String? _lokasiNama;
  String? _kategori;
  String? _suasana;

  static const List<String> _daftarKategori = <String>[
    'Kuliah',
    'Kelompok',
    'Organisasi',
    'Nongkrong',
    'Acara Kampus',
    'Pencapaian',
  ];

  static const List<String> _daftarSuasana = <String>[
    'Senang',
    'Bangga',
    'Seru',
    'Lelah tapi puas',
    'Haru',
  ];

  bool get _isEditing => widget.existingKartu != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingKartu;
    if (existing != null) {
      _judulController.text = existing.judul;
      _catatanController.text = existing.catatan;
      _fotoList.addAll(
        existing.fotoList.isNotEmpty
            ? existing.fotoList
            : <Uint8List>[existing.fotoBlob],
      );
      _tanggal = existing.tanggal;
      _latitude = existing.latitude;
      _longitude = existing.longitude;
      _lokasiNama = existing.lokasiNama;
      _kategori = existing.kategori;
      _suasana = existing.suasana;

      if (existing.fotoCount > _fotoList.length) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          final loaded = await context.read<KartuViewModel>().muatFotoKartu(
            existing,
          );
          if (!mounted || loaded.isEmpty) return;
          setState(() {
            _fotoList
              ..clear()
              ..addAll(loaded);
          });
        });
      }
    } else {
      _tanggal = DateTime.now();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ambilLokasiOtomatis();
      });
    }
  }

  @override
  void dispose() {
    _judulController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _ambilFotoKamera() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _fotoList.add(bytes);
      _selectedPreviewIndex = _fotoList.length - 1;
      _fotoBerubah = true;
    });
  }

  Future<void> _pilihBanyakFotoGaleri() async {
    final pickedList = await _picker.pickMultiImage(
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    if (pickedList.isEmpty) return;

    final newBytes = <Uint8List>[];
    for (final file in pickedList) {
      newBytes.add(await file.readAsBytes());
    }
    if (!mounted) return;
    setState(() {
      _fotoList.addAll(newBytes);
      _selectedPreviewIndex = _fotoList.length - 1;
      _fotoBerubah = true;
    });
  }

  void _hapusFotoPada(int index) {
    setState(() {
      _fotoList.removeAt(index);
      if (_selectedPreviewIndex >= _fotoList.length) {
        _selectedPreviewIndex = _fotoList.isEmpty ? 0 : _fotoList.length - 1;
      }
      _fotoBerubah = true;
    });
  }

  Future<void> _ambilLokasiOtomatis() async {
    final kartuVm = context.read<KartuViewModel>();
    final result = await kartuVm.ambilLokasiSaatIni();
    if (!mounted) return;

    if (result is Success<LokasiHasil>) {
      setState(() {
        _latitude = result.data.latitude;
        _longitude = result.data.longitude;
        _lokasiNama = result.data.lokasiNama;
      });
    }
  }

  Future<void> _pilihTanggal() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() {
        _tanggal = picked;
      });
    }
  }

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_fotoList.isEmpty) {
      AppSnackBar.show(
        context,
        'Pilih minimal satu foto momen terlebih dahulu.',
      );
      return;
    }

    final userId = context.read<AuthViewModel>().currentUser?.id;
    if (userId == null) return;

    final kartuVm = context.read<KartuViewModel>();
    final timelineVm = context.read<TimelineViewModel>();

    final Result<KartuModel> result;
    if (_isEditing) {
      result = await kartuVm.ubahKartu(
        existing: widget.existingKartu!,
        judul: _judulController.text,
        catatan: _catatanController.text,
        tanggal: _tanggal,
        fotoList: List<Uint8List>.from(_fotoList),
        fotoBerubah: _fotoBerubah,
        latitude: _latitude,
        longitude: _longitude,
        lokasiNama: _lokasiNama,
        kategori: _kategori,
        suasana: _suasana,
      );
    } else {
      result = await kartuVm.simpanKartuBaru(
        userId: userId,
        judul: _judulController.text,
        catatan: _catatanController.text,
        tanggal: _tanggal,
        fotoList: List<Uint8List>.from(_fotoList),
        latitude: _latitude,
        longitude: _longitude,
        lokasiNama: _lokasiNama,
        kategori: _kategori,
        suasana: _suasana,
      );
    }

    if (!mounted) return;

    switch (result) {
      case Success<KartuModel>(:final data):
        await timelineVm.loadTimeline(userId);
        if (!mounted) return;
        AppSnackBar.show(
          context,
          _isEditing
              ? 'Kenangan "${data.judul}" berhasil diperbarui.'
              : 'Kenangan "${data.judul}" berhasil disimpan.',
        );
        if (_isEditing) {
          Navigator.of(context).pop(data);
        } else {
          _resetForm();
          widget.onSaved?.call();
        }
      case Failure<KartuModel>(:final error):
        AppSnackBar.show(context, error.message);
    }
  }

  void _resetForm() {
    _judulController.clear();
    _catatanController.clear();
    setState(() {
      _fotoList.clear();
      _selectedPreviewIndex = 0;
      _fotoBerubah = false;
      _tanggal = DateTime.now();
      _latitude = null;
      _longitude = null;
      _lokasiNama = null;
      _kategori = null;
      _suasana = null;
    });
    _ambilLokasiOtomatis();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final kartuVm = context.watch<KartuViewModel>();
    final tanggalText = DateFormat('d MMMM yyyy', 'id_ID').format(_tanggal);

    final bodyContent = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          _PhotoCaptureBox(
            fotoList: _fotoList,
            selectedIndex: _selectedPreviewIndex,
            onSelectIndex: (index) {
              setState(() => _selectedPreviewIndex = index);
            },
            onRemoveIndex: _hapusFotoPada,
            onCameraTap: _ambilFotoKamera,
            onGalleryTap: _pilihBanyakFotoGaleri,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _judulController,
            textInputAction: TextInputAction.next,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Judul momen',
              hintText: 'Mis. Presentasi UAS Mobile Programming',
            ),
            validator: (value) {
              if ((value?.trim() ?? '').isEmpty) {
                return 'Judul momen tidak boleh kosong.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _catatanController,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Catatan kenangan',
              hintText: 'Ceritakan singkat apa yang terjadi pada momen ini...',
              alignLabelWithHint: true,
            ),
            validator: (value) {
              if ((value?.trim() ?? '').isEmpty) {
                return 'Catatan singkat wajib diisi.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Text('Kategori momen', style: textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _daftarKategori.map((item) {
              final selected = _kategori == item;
              return ChoiceChip(
                label: Text(item),
                selected: selected,
                onSelected: (value) {
                  setState(() => _kategori = value ? item : null);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text('Suasana hati', style: textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _daftarSuasana.map((item) {
              final selected = _suasana == item;
              return ChoiceChip(
                label: Text(item),
                selected: selected,
                onSelected: (value) {
                  setState(() => _suasana = value ? item : null);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _pilihTanggal,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(tanggalText),
            ),
          ),
          if (kartuVm.isFetchingLocation || _lokasiNama != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.accentMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: <Widget>[
                  if (kartuVm.isFetchingLocation)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.accent,
                      ),
                    )
                  else
                    Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: colors.accent,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      kartuVm.isFetchingLocation
                          ? 'Mencari lokasimu...'
                          : _lokasiNama!,
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          FilledButton(
            onPressed: kartuVm.isSaving ? null : _simpan,
            child: kartuVm.isSaving
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 10),
                      Text('Menyimpan kartu...'),
                    ],
                  )
                : Text(_isEditing ? 'Simpan perubahan' : 'Simpan kartu'),
          ),
        ],
      ),
    );

    if (_isEditing) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ubah kartu')),
        body: bodyContent,
      );
    }
    return bodyContent;
  }
}

class _PhotoCaptureBox extends StatelessWidget {
  const _PhotoCaptureBox({
    required this.fotoList,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onRemoveIndex,
    required this.onCameraTap,
    required this.onGalleryTap,
  });

  final List<Uint8List> fotoList;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final ValueChanged<int> onRemoveIndex;
  final VoidCallback onCameraTap;
  final VoidCallback onGalleryTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhotos = fotoList.isNotEmpty;
    final safeIndex = hasPhotos
        ? selectedIndex.clamp(0, fotoList.length - 1)
        : 0;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          Container(
            color: colors.surface,
            height: 260,
            width: double.infinity,
            child: hasPhotos
                ? Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      Image.memory(
                        fotoList[safeIndex],
                        fit: BoxFit.contain,
                        width: double.infinity,
                      ),
                      if (fotoList.length > 1)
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
                              '${safeIndex + 1} / ${fotoList.length} foto',
                              style: textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  )
                : Container(
                    color: colors.accentMuted,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.collections_outlined,
                          size: 40,
                          color: colors.accent,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Belum ada foto momen',
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pilih satu atau beberapa foto momen kuliahmu',
                          style: textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
          ),
          if (hasPhotos)
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                itemCount: fotoList.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final isSelected = index == safeIndex;
                  return Stack(
                    children: <Widget>[
                      InkWell(
                        onTap: () => onSelectIndex(index),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? colors.accent : colors.border,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.memory(
                              fotoList[index],
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: () => onRemoveIndex(index),
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: colors.textPrimary.withValues(alpha: 0.78),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCameraTap,
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('Kamera'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onGalleryTap,
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Pilih foto'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
