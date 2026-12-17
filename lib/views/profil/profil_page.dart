import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';

/// Menu 4: Halaman Profil yang menampilkan data akun pengguna dari Supabase Auth.
class ProfilPage extends StatelessWidget {
  const ProfilPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;
    final user = context.watch<AuthViewModel>().currentUser;
    final timelineVm = context.watch<TimelineViewModel>();

    if (user == null) {
      return const Center(child: Text('Pengguna belum masuk.'));
    }

    final joinedText = user.createdAt != null
        ? DateFormat('d MMMM yyyy', 'id_ID').format(user.createdAt!)
        : '-';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 28,
                  backgroundColor: colors.accent,
                  child: Text(
                    user.nama.isNotEmpty ? user.nama[0].toUpperCase() : 'M',
                    style: textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatCard(
                label: 'Total kartu',
                value: timelineVm.totalKartu.toString(),
                icon: Icons.collections_bookmark_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Tercadangkan',
                value: timelineVm.totalTersinkron.toString(),
                icon: Icons.cloud_done_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.badge_outlined, color: colors.accent),
                title: const Text('ID Pengguna'),
                subtitle: Text(user.id),
              ),
              const Divider(height: 1),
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
                leading: Icon(Icons.school_outlined, color: colors.accent),
                title: const Text('Status arsip'),
                subtitle: const Text('Jurnal kenangan kuliah pribadi'),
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
