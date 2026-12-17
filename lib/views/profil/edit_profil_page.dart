import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_snackbar.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Halaman untuk mengubah foto profil, nama, kampus, jurusan/kelas, dan bio.
class EditProfilPage extends StatefulWidget {
  const EditProfilPage({super.key});

  @override
  State<EditProfilPage> createState() => _EditProfilPageState();
}

class _EditProfilPageState extends State<EditProfilPage> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _kampusController = TextEditingController();
  final _jurusanController = TextEditingController();
  final _bioController = TextEditingController();
  final _picker = ImagePicker();

  Uint8List? _selectedAvatar;

  @override
  void initState() {
    super.initState();
    final authVm = context.read<AuthViewModel>();
    final user = authVm.currentUser;
    if (user != null) {
      _namaController.text = user.nama;
      _kampusController.text = user.kampus ?? '';
      _jurusanController.text = user.jurusan ?? '';
      _bioController.text = user.bio ?? '';
    }
    _selectedAvatar = authVm.avatarBytes;
  }

  @override
  void dispose() {
    _namaController.dispose();
    _kampusController.dispose();
    _jurusanController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pilihSumberFoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil dari kamera'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedAvatar = bytes;
    });
  }

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final authVm = context.read<AuthViewModel>();
    final ok = await authVm.updateProfile(
      nama: _namaController.text,
      kampus: _kampusController.text,
      jurusan: _jurusanController.text,
      bio: _bioController.text,
      newAvatarBytes: _selectedAvatar,
    );
    if (!mounted) return;

    if (ok) {
      AppSnackBar.show(context, 'Profil berhasil diperbarui.');
      Navigator.of(context).pop();
    } else if (authVm.errorMessage != null) {
      AppSnackBar.show(context, authVm.errorMessage!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final initial = _namaController.text.trim().isNotEmpty
        ? _namaController.text.trim()[0].toUpperCase()
        : 'M';

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profil')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: <Widget>[
            Center(
              child: InkWell(
                onTap: _pilihSumberFoto,
                borderRadius: BorderRadius.circular(50),
                child: Stack(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: colors.accent,
                      backgroundImage: _selectedAvatar != null
                          ? MemoryImage(_selectedAvatar!)
                          : null,
                      child: _selectedAvatar == null
                          ? Text(
                              initial,
                              style: textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: colors.cardSurface,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.border),
                        ),
                        child: Icon(
                          Icons.camera_alt_outlined,
                          size: 16,
                          color: colors.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _pilihSumberFoto,
                child: const Text('Ubah foto profil'),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _namaController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nama lengkap',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) {
                if ((value?.trim() ?? '').length < 2) {
                  return 'Nama minimal 2 karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _kampusController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Kampus / Universitas',
                hintText: 'Mis. Universitas Pamulang',
                prefixIcon: Icon(Icons.school_outlined),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _jurusanController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Jurusan / Kelas',
                hintText: 'Mis. Sistem Informasi • 04SIFE001',
                prefixIcon: Icon(Icons.class_outlined),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _bioController,
              maxLines: 3,
              maxLength: 140,
              decoration: const InputDecoration(
                labelText: 'Bio singkat',
                hintText: 'Ceritakan sedikit tentang perjalanan kuliahmu...',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: authVm.isLoading ? null : _simpan,
              child: authVm.isLoading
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
                        Text('Menyimpan profil...'),
                      ],
                    )
                  : const Text('Simpan perubahan'),
            ),
          ],
        ),
      ),
    );
  }
}
