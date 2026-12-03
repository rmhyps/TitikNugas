import 'package:geolocator/geolocator.dart';

enum LocationStatus { ready, serviceDisabled, denied, deniedForever, error }

class LocationResult {
  const LocationResult({
    required this.status,
    this.lat,
    this.lng,
    this.message,
  });

  final LocationStatus status;
  final double? lat;
  final double? lng;
  final String? message;

  bool get hasCoordinates =>
      status == LocationStatus.ready && lat != null && lng != null;
}

/// Membungkus izin GPS, pengambilan koordinat saat ini, dan hitung jarak.
class LocationService {
  const LocationService();

  static const defaultLat = -7.9522;
  static const defaultLng = 112.6137;

  Future<LocationResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          status: LocationStatus.serviceDisabled,
          message: 'GPS perangkat belum aktif.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationResult(
            status: LocationStatus.denied,
            message: 'Izin lokasi ditolak.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          status: LocationStatus.deniedForever,
          message: 'Izin lokasi diblokir. Aktifkan lewat pengaturan aplikasi.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      return LocationResult(
        status: LocationStatus.ready,
        lat: position.latitude,
        lng: position.longitude,
      );
    } on Exception {
      return const LocationResult(
        status: LocationStatus.error,
        message: 'Lokasi belum bisa diambil. Coba lagi.',
      );
    }
  }

  double distanceMeters(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }

  String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = (meters / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return '$km km';
  }
}
