import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_env.dart';
import 'core/theme/app_theme.dart';
import 'repositories/kartu_repository.dart';
import 'services/auth_service.dart';
import 'services/fcm_service.dart';
import 'services/location_service.dart';
import 'services/sqlite_service.dart';
import 'services/storage_service.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/kartu_viewmodel.dart';
import 'viewmodels/pengaturan_viewmodel.dart';
import 'viewmodels/timeline_viewmodel.dart';
import 'views/auth/login_page.dart';
import 'views/common/gps_gate.dart';
import 'views/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  if (AppEnv.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppEnv.supabaseUrl,
      publishableKey: AppEnv.supabaseAnonKey,
    );
  }

  final fcmService = FcmService();
  await fcmService.initialize();

  final sqliteService = SqliteService();
  const storageService = StorageService();
  const authService = AuthService();
  const locationService = LocationService();
  final repository = KartuRepository(
    sqliteService: sqliteService,
    storageService: storageService,
  );

  runApp(
    MemorixApp(
      fcmService: fcmService,
      authService: authService,
      locationService: locationService,
      repository: repository,
    ),
  );
}

class MemorixApp extends StatelessWidget {
  const MemorixApp({
    super.key,
    required this.fcmService,
    required this.authService,
    required this.locationService,
    required this.repository,
  });

  final FcmService fcmService;
  final AuthService authService;
  final LocationService locationService;
  final KartuRepository repository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(authService: authService),
        ),
        ChangeNotifierProvider<TimelineViewModel>(
          create: (_) => TimelineViewModel(repository: repository),
        ),
        ChangeNotifierProvider<KartuViewModel>(
          create: (_) => KartuViewModel(
            repository: repository,
            locationService: locationService,
          ),
        ),
        ChangeNotifierProvider<PengaturanViewModel>(
          create: (_) => PengaturanViewModel(fcmService: fcmService),
        ),
      ],
      child: MaterialApp(
        title: 'Memorix',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.buildLightTheme(),
        locale: const Locale('id', 'ID'),
        supportedLocales: const <Locale>[
          Locale('id', 'ID'),
          Locale('en', 'US'),
        ],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: GpsGate(
          locationService: locationService,
          child: const _AuthGate(),
        ),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = context.select<AuthViewModel, bool>(
      (vm) => vm.isAuthenticated,
    );
    return isAuthenticated ? const HomeShell() : const LoginPage();
  }
}
