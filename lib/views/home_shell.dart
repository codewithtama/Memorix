import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_snackbar.dart';
import '../../services/patch_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/pengaturan_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';
import 'kartu/buat_kartu_page.dart';
import 'pengaturan/pengaturan_page.dart';
import 'profil/profil_page.dart';
import 'timeline/timeline_page.dart';

/// Shell navigasi utama Memorix.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;

  static const List<String> _titles = <String>[
    'Memorix',
    'Buat Kartu',
    'Profil',
    'Pengaturan',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final pengaturanVm = context.read<PengaturanViewModel>();
      await pengaturanVm.loadSettings();
      if (!mounted) return;

      final userId = context.read<AuthViewModel>().currentUser?.id;
      if (userId != null) {
        final timelineVm = context.read<TimelineViewModel>();
        await timelineVm.loadTimeline(userId);
        if (!mounted) return;
        await pengaturanVm.checkAndTriggerThrowbackReminder(
          timelineVm.kenanganTahunLalu,
        );
        if (!mounted) return;
        await timelineVm.sinkronisasiOtomatis(userId);
      }
      if (!mounted) return;
      final patchResult = await pengaturanVm.periksaDanUnduhPatch();
      if (!mounted) return;
      if (patchResult == PatchCheckResult.updatedAndRestartRequired ||
          patchResult == PatchCheckResult.restartPending) {
        AppSnackBar.show(
          context,
          'Pembaruan baru sudah siap. Buka ulang aplikasi untuk menerapkan.',
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final userId = context.read<AuthViewModel>().currentUser?.id;
      if (userId != null) {
        context.read<TimelineViewModel>().sinkronisasiOtomatis(userId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      TimelinePage(onCreateCardTap: () => setState(() => _selectedIndex = 1)),
      BuatKartuPage(onSaved: () => setState(() => _selectedIndex = 0)),
      const ProfilPage(),
      const PengaturanPage(),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(_titles[_selectedIndex])),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.view_agenda_outlined),
            selectedIcon: Icon(Icons.view_agenda),
            label: 'Timeline',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_a_photo_outlined),
            selectedIcon: Icon(Icons.add_a_photo),
            label: 'Buat Kartu',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}
