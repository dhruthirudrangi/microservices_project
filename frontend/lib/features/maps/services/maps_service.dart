import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/place.dart';

class MapsService {
  static const _headers = {
    'User-Agent': 'RideBookingStudentDemo/1.0 (Android app)',
  };

  Future<List<Place>> search(String query) async {
    final response = await http
        .get(
          Uri.https('nominatim.openstreetmap.org', '/search', {
            'q': query,
            'format': 'jsonv2',
            'limit': '5',
          }),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw MapsException('Address search failed (${response.statusCode})');
    }
    final results = jsonDecode(response.body) as List<dynamic>;
    return results.map((item) {
      final result = item as Map<String, dynamic>;
      return Place(
        name: result['display_name'] as String,
        latitude: double.parse(result['lat'] as String),
        longitude: double.parse(result['lon'] as String),
      );
    }).toList();
  }

  Future<Place?> reverse(LatLng point) async {
    final response = await http
        .get(
          Uri.https('nominatim.openstreetmap.org', '/reverse', {
            'lat': point.latitude.toString(),
            'lon': point.longitude.toString(),
            'format': 'jsonv2',
          }),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw MapsException('Address lookup failed (${response.statusCode})');
    }
    final result = jsonDecode(response.body) as Map<String, dynamic>;
    final name = result['display_name'] as String?;
    if (name == null) return null;
    return Place(
      name: name,
      latitude: point.latitude,
      longitude: point.longitude,
    );
  }

  Future<RoutePlan> route(Place start, Place end) async {
    final response = await http
        .get(
          Uri.https(
            'router.project-osrm.org',
            '/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}',
            {'overview': 'full', 'geometries': 'geojson'},
          ),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw MapsException('Route lookup failed (${response.statusCode})');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final routes = body['routes'] as List<dynamic>;
    if (routes.isEmpty) throw const MapsException('No drivable route was found');
    final route = routes.first as Map<String, dynamic>;
    final geometry = route['geometry'] as Map<String, dynamic>;
    final coordinates = geometry['coordinates'] as List<dynamic>;
    return RoutePlan(
      points: coordinates
          .map((pair) {
            final coordinate = pair as List<dynamic>;
            return LatLng(
              (coordinate[1] as num).toDouble(),
              (coordinate[0] as num).toDouble(),
            );
          })
          .toList(),
      distanceKm: (route['distance'] as num).toDouble() / 1000,
      durationMinutes: (route['duration'] as num).toDouble() / 60,
    );
  }
}

class MapsException implements Exception {
  const MapsException(this.message);

  final String message;

  @override
  String toString() => message;
}
