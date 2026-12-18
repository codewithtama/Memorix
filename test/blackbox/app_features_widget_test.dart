import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uas_dimas/core/theme/app_theme.dart';
import 'package:uas_dimas/models/kartu_model.dart';
import 'package:uas_dimas/models/pengguna_model.dart';
import 'package:uas_dimas/repositories/kartu_repository.dart';
import 'package:uas_dimas/services/auth_service.dart';
import 'package:uas_dimas/services/fcm_service.dart';
import 'package:uas_dimas/services/location_service.dart';
import 'package:uas_dimas/services/sqlite_service.dart';
import 'package:uas_dimas/services/storage_service.dart';
import 'package:uas_dimas/viewmodels/auth_viewmodel.dart';
import 'package:uas_dimas/viewmodels/kartu_viewmodel.dart';
import 'package:uas_dimas/viewmodels/pengaturan_viewmodel.dart';
import 'package:uas_dimas/viewmodels/timeline_viewmodel.dart';
import 'package:uas_dimas/views/kartu/buat_kartu_page.dart';
import 'package:uas_dimas/views/kartu/detail_kartu_page.dart';
import 'package:uas_dimas/views/pengaturan/pengaturan_page.dart';
import 'package:uas_dimas/views/profil/profil_page.dart';
import 'package:uas_dimas/views/timeline/timeline_page.dart';

// 1x1 transparent PNG bytes valid untuk Image.memory di widget test.
final Uint8List _validPngBytes = Uint8List.fromList(<int>[
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  1,
  8,
  6,
  0,
  0,
  0,
  31,
  21,
  196,
  137,
  0,
  0,
  0,
  10,
  73,
  68,
  65,
  84,
  120,
  156,
  99,
  0,
  1,
  0,
  0,
  5,
  0,
  1,
  13,
  10,
  45,
  180,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130,
]);

class _FakeSignedInAuthService extends AuthService {
  @override
  PenggunaModel? get currentUser => PenggunaModel(
    id: 'u1',
    email: 'dimas@unpam.ac.id',
    nama: 'Dimas Alfa',
    kampus: 'Universitas Pamulang',
    jurusan: 'Sistem Informasi',
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  sqfliteFfiInit();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  Widget wrapWithProviders(Widget child, {SqliteService? customSqlite}) {
    final sqlite =
        customSqlite ??
        SqliteService(
          customOpener: () => databaseFactoryFfi.openDatabase(
            inMemoryDatabasePath,
            options: OpenDatabaseOptions(
              version: 4,
              onCreate: SqliteService.createSchema,
            ),
          ),
        );
    final repo = KartuRepository(
      sqliteService: sqlite,
      storageService: const StorageService(),
    );

    return MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(authService: _FakeSignedInAuthService()),
        ),
        ChangeNotifierProvider<TimelineViewModel>(
          create: (_) => TimelineViewModel(repository: repo),
        ),
        ChangeNotifierProvider<KartuViewModel>(
          create: (_) => KartuViewModel(
            repository: repo,
            locationService: const LocationService(),
          ),
        ),
        ChangeNotifierProvider<PengaturanViewModel>(
          create: (_) => PengaturanViewModel(fcmService: FcmService()),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.buildLightTheme(),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets(
    'DetailKartuPage hanya memiliki tepat 1 tombol Favorit (regression)',
    (tester) async {
      final now = DateTime(2026, 12, 18);
      final kartu = KartuModel(
        id: 1,
        userId: 'u1',
        judul: 'Sidang Akhir',
        catatan: 'Lulus tepat waktu',
        tanggal: now,
        lokasiNama: 'Pamulang',
        kategori: 'Pencapaian',
        suasana: 'Bangga',
        fotoBlob: _validPngBytes,
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(wrapWithProviders(DetailKartuPage(kartu: kartu)));
      await tester.pump();

      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(find.byIcon(Icons.share_outlined), findsOneWidget);
      expect(find.text('Ubah kartu'), findsNothing);
      expect(find.byType(PopupMenuButton<String>), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(find.text('Ubah kenangan'), findsOneWidget);
      expect(find.text('Hapus kenangan'), findsOneWidget);
      expect(find.text('Pencapaian'), findsAtLeastNWidgets(1));
      expect(find.text('Bangga'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets('BuatKartuPage mengizinkan simpan tanpa judul dan catatan', (
    tester,
  ) async {
    await tester.pumpWidget(wrapWithProviders(const BuatKartuPage()));
    await tester.pump();

    expect(find.text('Judul momen (opsional)'), findsOneWidget);
    expect(find.text('Catatan kenangan (opsional)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Kuliah'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kuliah'), findsOneWidget);
    expect(find.text('Senang'), findsOneWidget);

    await tester.tap(find.text('Kuliah'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Simpan kartu'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Simpan kartu'));
    await tester.pump();

    expect(
      find.text('Pilih minimal satu foto momen terlebih dahulu.'),
      findsOneWidget,
    );
  });

  testWidgets('TimelinePage menampilkan empty state dan greeting', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapWithProviders(TimelinePage(onCreateCardTap: () {})),
    );
    await tester.pump();

    expect(find.text('Belum ada kartu kenangan'), findsOneWidget);
    expect(find.text('Buat kartu pertama'), findsOneWidget);
  });

  testWidgets('ProfilPage dan PengaturanPage bebas istilah teknikal', (
    tester,
  ) async {
    await tester.pumpWidget(wrapWithProviders(const ProfilPage()));
    await tester.pump();

    expect(find.text('Dimas Alfa'), findsOneWidget);
    expect(find.text('Edit profil'), findsOneWidget);
    expect(find.textContaining('SQLite'), findsNothing);
    expect(find.textContaining('Supabase'), findsNothing);

    await tester.pumpWidget(wrapWithProviders(const PengaturanPage()));
    await tester.pump();

    expect(find.text('Pengingat kenangan'), findsOneWidget);
    expect(find.text('Cadangan otomatis'), findsOneWidget);
    expect(find.text('Pembaruan aplikasi'), findsOneWidget);
    expect(find.textContaining('FCM'), findsNothing);
    expect(find.textContaining('Shorebird'), findsNothing);
    expect(find.textContaining('Supabase'), findsNothing);
    expect(find.textContaining('SQLite'), findsNothing);
  });
}
