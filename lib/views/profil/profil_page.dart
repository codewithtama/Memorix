import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';
import 'edit_profil_page.dart';

/// Menu 4: Halaman Profil yang menampilkan ringkasan akun, bio, statistik, dan tombol edit.
class ProfilPage extends StatelessWidget {
  const ProfilPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final user = authVm.currentUser;
    final avatarBytes = authVm.avatarBytes;
    final timelineVm = context.watch<TimelineViewModel>();

    if (user == null) {
      return const Center(child: Text('Kamu belum masuk ke akun.'));
    }

    final joinedText = user.createdAt != null
        ? DateFormat('d MMMM yyyy', 'id_ID').format(user.createdAt!)
        : '-';
    final backupSummary = timelineVm.totalTertunda == 0
        ? 'Semua kenangan tersimpan aman'
        : '${timelineVm.totalTertunda} kenangan menunggu cadangan';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: colors.accent,
                      backgroundImage: avatarBytes != null
                          ? MemoryImage(avatarBytes)
                          : null,
                      child: avatarBytes == null
                          ? Text(
                              user.nama.isNotEmpty
                                  ? user.nama[0].toUpperCase()
                                  : 'M',
                              style: textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(user.nama, style: textTheme.titleLarge),
                          const SizedBox(height: 2),
                          Text(user.email, style: textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const EditProfilPage(),
                          ),
                        );
                      },
                      tooltip: 'Edit profil',
                      icon: Icon(Icons.edit_outlined, color: colors.accent),
                    ),
                  ],
                ),
                if (user.bio != null && user.bio!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(user.bio!, style: textTheme.bodyLarge),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const EditProfilPage(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit profil'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatCard(
                label: 'Kenangan',
                value: timelineVm.totalKartu.toString(),
                icon: Icons.collections_bookmark_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Foto',
                value: timelineVm.totalFoto.toString(),
                icon: Icons.photo_library_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Lokasi',
                value: timelineVm.totalLokasiUnik.toString(),
                icon: Icons.location_on_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: <Widget>[
              if (user.kampus != null && user.kampus!.isNotEmpty) ...<Widget>[
                ListTile(
                  leading: Icon(Icons.school_outlined, color: colors.accent),
                  title: const Text('Kampus'),
                  subtitle: Text(user.kampus!),
                ),
                const Divider(height: 1),
              ],
              if (user.jurusan != null && user.jurusan!.isNotEmpty) ...<Widget>[
                ListTile(
                  leading: Icon(Icons.class_outlined, color: colors.accent),
                  title: const Text('Jurusan / Kelas'),
                  subtitle: Text(user.jurusan!),
                ),
                const Divider(height: 1),
              ],
              ListTile(
                leading: Icon(
                  Icons.event_available_outlined,
                  color: colors.accent,
                ),
                title: const Text('Bergabung sejak'),
                subtitle: Text(joinedText),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.cloud_done_outlined, color: colors.accent),
                title: const Text('Status cadangan'),
                subtitle: Text(backupSummary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: colors.accent, size: 22),
            const SizedBox(height: 10),
            Text(value, style: textTheme.headlineSmall),
            const SizedBox(height: 2),
            Text(label, style: textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
