import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/location_service.dart';

/// Gerbang wajib GPS: memastikan layanan GPS & izin lokasi aktif saat aplikasi dibuka.
class GpsGate extends StatefulWidget {
  const GpsGate({
    super.key,
    required this.locationService,
    required this.child,
  });

  final LocationService locationService;
  final Widget child;

  @override
  State<GpsGate> createState() => _GpsGateState();
}

class _GpsGateState extends State<GpsGate> with WidgetsBindingObserver {
  LocationGateStatus? _status;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _status != LocationGateStatus.ready) {
      _checkLocation();
    }
  }

  Future<void> _checkLocation() async {
    setState(() => _isChecking = true);
    final status = await widget.locationService.ensureLocationReady();
    if (!mounted) return;
    setState(() {
      _status = status;
      _isChecking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_status == LocationGateStatus.ready) {
      return widget.child;
    }

    final colors = context.memorixColors;
    final textTheme = Theme.of(context).textTheme;

    if (_isChecking && _status == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircularProgressIndicator(),
              const SizedBox(height: 14),
              Text('Memeriksa kesiapan GPS...', style: textTheme.bodyMedium),
            ],
          ),
        ),
      );
    }

    final isServiceOff = _status == LocationGateStatus.serviceDisabled;
    final isPermanentDenied =
        _status == LocationGateStatus.permissionDeniedForever;

    final title = isServiceOff
        ? 'Nyalakan GPS untuk Memorix'
        : 'Izin lokasi diperlukan';
    final description = isServiceOff
        ? 'Memorix membutuhkan GPS aktif agar setiap kartu kenangan otomatis mencatat lokasi momen Anda tanpa tombol manual.'
        : isPermanentDenied
        ? 'Izin lokasi ditolak permanen. Aktifkan izin lokasi melalui pengaturan aplikasi agar Memorix dapat digunakan.'
        : 'Izinkan akses lokasi agar Memorix dapat menandai lokasi kartu kenangan Anda secara otomatis.';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: colors.accentMuted,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      isServiceOff
                          ? Icons.location_off_outlined
                          : Icons.my_location_outlined,
                      size: 34,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    style: textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    description,
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 26),
                  FilledButton.icon(
                    onPressed: _isChecking
                        ? null
                        : () async {
                            if (isServiceOff) {
                              await widget.locationService
                                  .openLocationSettings();
                            } else if (isPermanentDenied) {
                              await widget.locationService.openAppSettings();
                            } else {
                              await _checkLocation();
                            }
                          },
                    icon: Icon(
                      isServiceOff || isPermanentDenied
                          ? Icons.settings_outlined
                          : Icons.location_on_outlined,
                    ),
                    label: Text(
                      isServiceOff
                          ? 'Aktifkan GPS'
                          : isPermanentDenied
                          ? 'Buka pengaturan izin'
                          : 'Izinkan lokasi',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _isChecking ? null : _checkLocation,
                      child: Text(
                        _isChecking ? 'Memeriksa GPS...' : 'Periksa ulang',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
