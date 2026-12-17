import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../core/utils/result.dart';

/// Status kesiapan GPS dan izin lokasi saat aplikasi dibuka.
enum LocationGateStatus {
  ready,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
}

/// Hasil pembacaan lokasi GPS beserta nama alamat yang mudah dibaca.
class LokasiHasil {
  const LokasiHasil({
    required this.latitude,
    required this.longitude,
    required this.lokasiNama,
  });

  final double latitude;
  final double longitude;
  final String lokasiNama;
}

/// Layanan GPS dan reverse geocoding untuk menandai lokasi momen kuliah.
class LocationService {
  const LocationService();

  Future<LocationGateStatus> ensureLocationReady() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationGateStatus.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      return LocationGateStatus.permissionDenied;
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationGateStatus.permissionDeniedForever;
    }
    return LocationGateStatus.ready;
  }

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<Result<LokasiHasil>> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const Failure<LokasiHasil>(
          LocationFailure(
            'Lokasi perangkat sedang nonaktif. Aktifkan lokasi terlebih dahulu.',
          ),
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const Failure<LokasiHasil>(
          LocationFailure('Izin lokasi ditolak oleh pengguna.'),
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const Failure<LokasiHasil>(
          LocationFailure(
            'Izin lokasi ditolak permanen. Ubah izin melalui Pengaturan aplikasi.',
          ),
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );

      final namaLokasi = await _resolveAddress(
        position.latitude,
        position.longitude,
      );

      return Success<LokasiHasil>(
        LokasiHasil(
          latitude: position.latitude,
          longitude: position.longitude,
          lokasiNama: namaLokasi,
        ),
      );
    } catch (_) {
      return const Failure<LokasiHasil>(
        LocationFailure('Tidak dapat mengambil lokasi saat ini.'),
      );
    }
  }

  Future<String> _resolveAddress(double lat, double lng) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isEmpty) {
        return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
      }
      final place = placemarks.first;
      final parts = <String>[
        if (place.subLocality != null && place.subLocality!.isNotEmpty)
          place.subLocality!,
        if (place.locality != null && place.locality!.isNotEmpty)
          place.locality!,
        if (place.subAdministrativeArea != null &&
            place.subAdministrativeArea!.isNotEmpty &&
            place.subAdministrativeArea != place.locality)
          place.subAdministrativeArea!,
      ];
      if (parts.isEmpty) {
        return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
      }
      return parts.take(2).join(', ');
    } catch (_) {
      return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
    }
  }
}
