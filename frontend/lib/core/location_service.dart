import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

class LocationService {
  static const _channel = MethodChannel('ridebooking/location');

  static Future<LatLng> currentLocation() async {
    final result = await _channel.invokeMapMethod<String, double>(
      'currentLocation',
    );
    if (result == null || result['latitude'] == null || result['longitude'] == null) {
      throw PlatformException(
        code: 'LOCATION_UNAVAILABLE',
        message: 'The device did not return a location.',
      );
    }
    return LatLng(result['latitude']!, result['longitude']!);
  }
}
