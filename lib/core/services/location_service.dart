import 'package:geolocator/geolocator.dart';

class LocationResult {
  const LocationResult({
    this.latitude,
    this.longitude,
    this.errorMessage,
  });

  final double? latitude;
  final double? longitude;
  final String? errorMessage;

  bool get hasCoordinates => latitude != null && longitude != null;
}

/// Helper GPS yang aman: tidak pernah melempar exception tak tertangani saat
/// izin lokasi ditolak, GPS mati, atau timeout — UI langsung fallback ke dropdown area.
class LocationService {
  const LocationService();

  Future<LocationResult> getCurrentPositionSafely() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          errorMessage:
              'Layanan GPS tidak aktif. Silakan pilih area/gedung kampus secara manual.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationResult(
          errorMessage:
              'Izin lokasi ditolak. Silakan pilih area/gedung kampus secara manual.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );

      return LocationResult(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      return const LocationResult(
        errorMessage:
            'Gagal mengambil koordinat GPS. Silakan pilih area/gedung kampus secara manual.',
      );
    }
  }
}
