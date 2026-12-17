import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/result.dart';
import '../../models/kartu_model.dart';
import '../../services/location_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/kartu_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';

/// Menu 2: Halaman untuk membuat kartu kenangan baru atau mengubah kartu yang ada.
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

  Uint8List? _fotoBlob;
  bool _fotoBerubah = false;
  late DateTime _tanggal;
  double? _latitude;
  double? _longitude;
  String? _lokasiNama;

  bool get _isEditing => widget.existingKartu != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingKartu;
    if (existing != null) {
      _judulController.text = existing.judul;
      _catatanController.text = existing.catatan;
      _fotoBlob = existing.fotoBlob;
      _tanggal = existing.tanggal;
      _latitude = existing.latitude;
      _longitude = existing.longitude;
      _lokasiNama = existing.lokasiNama;
    } else {
      _tanggal = DateTime.now();
    }
  }

  @override
  void dispose() {
    _judulController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _ambilFoto(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _fotoBlob = bytes;
      _fotoBerubah = true;
    });
  }

  Future<void> _ambilLokasiGps() async {
    final kartuVm = context.read<KartuViewModel>();
    final result = await kartuVm.ambilLokasiSaatIni();
    if (!mounted) return;

    switch (result) {
      case Success<LokasiHasil>(:final data):
        setState(() {
          _latitude = data.latitude;
          _longitude = data.longitude;
          _lokasiNama = data.lokasiNama;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lokasi ditemukan: ${data.lokasiNama}')),
        );
      case Failure<LokasiHasil>(:final error):
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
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
    if (_fotoBlob == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ambil foto momen terlebih dahulu menggunakan kamera.'),
        ),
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
        fotoBlob: _fotoBlob!,
        fotoBerubah: _fotoBerubah,
        latitude: _latitude,
        longitude: _longitude,
        lokasiNama: _lokasiNama,
      );
    } else {
      result = await kartuVm.simpanKartuBaru(
        userId: userId,
        judul: _judulController.text,
        catatan: _catatanController.text,
        tanggal: _tanggal,
        fotoBlob: _fotoBlob!,
        latitude: _latitude,
        longitude: _longitude,
        lokasiNama: _lokasiNama,
      );
    }

    if (!mounted) return;

    switch (result) {
      case Success<KartuModel>(:final data):
        await timelineVm.loadTimeline(userId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? 'Kartu "${data.judul}" berhasil diperbarui.'
                  : 'Kartu "${data.judul}" tersimpan ke SQLite.',
            ),
          ),
        );
        if (_isEditing) {
          Navigator.of(context).pop(data);
        } else {
          _resetForm();
          widget.onSaved?.call();
        }
      case Failure<KartuModel>(:final error):
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void _resetForm() {
    _judulController.clear();
    _catatanController.clear();
    setState(() {
      _fotoBlob = null;
      _fotoBerubah = false;
      _tanggal = DateTime.now();
      _latitude = null;
      _longitude = null;
      _lokasiNama = null;
    });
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
            fotoBlob: _fotoBlob,
            onCameraTap: () => _ambilFoto(ImageSource.camera),
            onGalleryTap: () => _ambilFoto(ImageSource.gallery),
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
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pilihTanggal,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(tanggalText),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: kartuVm.isFetchingLocation
                      ? null
                      : _ambilLokasiGps,
                  icon: kartuVm.isFetchingLocation
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_outlined, size: 18),
                  label: Text(
                    kartuVm.isFetchingLocation ? 'Mencari GPS...' : 'Ambil GPS',
                  ),
                ),
              ),
            ],
          ),
          if (_lokasiNama != null) ...<Widget>[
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
                  Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: colors.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _lokasiNama!,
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
    required this.fotoBlob,
    required this.onCameraTap,
    required this.onGalleryTap,
  });

  final Uint8List? fotoBlob;
  final VoidCallback onCameraTap;
  final VoidCallback onGalleryTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          AspectRatio(
            aspectRatio: 16 / 10,
            child: fotoBlob != null
                ? Image.memory(
                    fotoBlob!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                  )
                : Container(
                    color: colors.accentMuted,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.camera_alt_outlined,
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
                          'Foto akan disimpan sebagai BLOB di SQLite',
                          style: textTheme.labelMedium,
                        ),
                      ],
                    ),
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
                    label: const Text('Galeri'),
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
