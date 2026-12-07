import 'package:latlong2/latlong.dart';

class Place {
  const Place({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;

  LatLng get point => LatLng(latitude, longitude);
}

class RoutePlan {
  const RoutePlan({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
  });

  final List<LatLng> points;
  final double distanceKm;
  final double durationMinutes;
}
