import 'dart:async';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location_service.dart';
import '../../../core/session.dart';
import '../../maps/models/place.dart';
import '../../maps/services/maps_service.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key, required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  static const _defaultCenter = LatLng(12.9716, 77.5946);
  final _session = RideSession.instance;
  final _maps = MapsService();
  final _mapController = MapController();
  final _pickupController = TextEditingController();
  final _destinationController = TextEditingController();
  final _rideTypes = const ['bike', 'auto', 'mini', 'sedan'];
  Place? _pickup;
  Place? _destination;
  RoutePlan? _route;
  LatLng? _driverLocation;
  List<Place> _suggestions = [];
  Map<String, dynamic>? _quote;
  Map<String, dynamic>? _activeRide;
  Timer? _rideTimer;
  String _searchTarget = 'destination';
  String _rideType = 'mini';
  String? _error;
  bool _searching = false;
  bool _busy = false;

  @override
  void dispose() {
    _rideTimer?.cancel();
    _pickupController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _searchAddress(String target) async {
    final query = target == 'pickup'
        ? _pickupController.text.trim()
        : _destinationController.text.trim();
    if (query.length < 3) {
      setState(() => _error = 'Enter at least 3 characters to search');
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
      _searchTarget = target;
      _suggestions = [];
    });
    try {
      final results = await _maps.search(query);
      if (mounted) setState(() => _suggestions = results);
      if (results.isEmpty && mounted) setState(() => _error = 'No places found');
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _selectPlace(Place place) async {
    setState(() {
      if (_searchTarget == 'pickup') {
        _pickup = place;
        _pickupController.text = place.name;
      } else {
        _destination = place;
        _destinationController.text = place.name;
      }
      _suggestions = [];
      _error = null;
    });
    _mapController.move(place.point, 14);
    await _refreshRoute();
  }

  Future<void> _setMapPoint(LatLng point) async {
    final isPickup = _searchTarget == 'pickup';
    var place = Place(
      name: '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
      latitude: point.latitude,
      longitude: point.longitude,
    );
    String? lookupError;
    try {
      place = await _maps.reverse(point) ?? place;
    } on Exception catch (error) {
      lookupError = 'Using selected coordinates; address lookup failed: $error';
    }
    if (!mounted) return;
    setState(() {
      if (isPickup) {
        _pickup = place;
        _pickupController.text = place.name;
      } else {
        _destination = place;
        _destinationController.text = place.name;
      }
      _suggestions = [];
      _error = lookupError;
    });
    await _refreshRoute();
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _busy = true);
    try {
      final point = await LocationService.currentLocation();
      _searchTarget = 'pickup';
      await _setMapPoint(point);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Current location selected as pickup')),
        );
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Location unavailable: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshRoute() async {
    final start = _pickup;
    final end = _destination;
    if (start == null || end == null) {
      setState(() {
        _route = null;
        _quote = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final route = await _maps.route(start, end);
      if (!mounted) return;
      setState(() => _route = route);
      await _getQuote();
      final bounds = LatLngBounds.fromPoints(route.points);
      _mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(50)),
      );
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic> _ridePayload() {
    final pickup = _pickup!;
    final destination = _destination!;
    return {
      'pickup_address': pickup.name,
      'destination_address': destination.name,
      'pickup_latitude': pickup.latitude,
      'pickup_longitude': pickup.longitude,
      'destination_latitude': destination.latitude,
      'destination_longitude': destination.longitude,
      'ride_type': _rideType,
      if (_route != null) 'distance_km': _route!.distanceKm,
    };
  }

  Future<void> _getQuote() async {
    if (_pickup == null || _destination == null || _route == null) return;
    try {
      final response = await _session.api.post('/rides/quote', _ridePayload());
      if (mounted) setState(() => _quote = RideSession.decodeObject(response.body));
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Fare estimate unavailable: $error');
    }
  }

  Future<void> _bookRide() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await _session.api.post('/rides/book', _ridePayload());
      final ride = RideSession.decodeObject(response.body);
      if (!mounted) return;
      setState(() => _activeRide = ride);
      _startRideTracking();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ride #${ride['id']} booked')),
      );
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Could not book ride: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startRideTracking() {
    _rideTimer?.cancel();
    _rideTimer = Timer.periodic(const Duration(seconds: 5), (_) => _refreshActiveRide());
  }

  Future<void> _refreshActiveRide() async {
    final ride = _activeRide;
    if (ride == null) return;
    try {
      final response = await _session.api.get('/rides/${ride['id']}');
      final updated = RideSession.decodeObject(response.body);
      if (!mounted) return;
      setState(() => _activeRide = updated);
      if (updated['status'] == 'completed' || updated['status'] == 'cancelled') {
        _rideTimer?.cancel();
      }
      if (updated['driver_id'] != null) {
        final locationsResponse = await _session.api.get(
          '/rides/${ride['id']}/locations',
        );
        final locations = RideSession.decodeList(locationsResponse.body);
        if (locations.isNotEmpty && mounted) {
          final latest = locations.last as Map<String, dynamic>;
          setState(() {
            _driverLocation = LatLng(
              (latest['latitude'] as num).toDouble(),
              (latest['longitude'] as num).toDouble(),
            );
          });
        }
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Ride update failed: $error');
    }
  }

  Future<void> _cancelRide() async {
    final ride = _activeRide;
    if (ride == null) return;
    try {
      final response = await _session.api.post('/rides/${ride['id']}/cancel');
      setState(() => _activeRide = RideSession.decodeObject(response.body));
      _rideTimer?.cancel();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _showHistory() async {
    try {
      final response = await _session.api.get('/rides/history');
      final rides = RideSession.decodeList(response.body);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Your rides', style: Theme.of(context).textTheme.titleLarge),
                ),
                Expanded(
                  child: rides.isEmpty
                      ? const Center(child: Text('No rides yet'))
                      : ListView.builder(
                          itemCount: rides.length,
                          itemBuilder: (context, index) {
                            final ride = rides[index] as Map<String, dynamic>;
                            return ListTile(
                              leading: const Icon(Icons.route),
                              title: Text('${ride['pickup_address']} → ${ride['destination_address']}'),
                              subtitle: Text('${ride['status']} • ${ride['ride_type']}'),
                              trailing: Text('₹${ride['fare']}'),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'History unavailable: $error');
    }
  }

  List<Marker> get _markers {
    final markers = <Marker>[];
    if (_pickup != null) {
      markers.add(_marker(_pickup!.point, Icons.trip_origin, Colors.green));
    }
    if (_destination != null) {
      markers.add(_marker(_destination!.point, Icons.location_on, Colors.red));
    }
    if (_driverLocation != null) {
      markers.add(_marker(_driverLocation!, Icons.local_taxi, Colors.blue));
    }
    return markers;
  }

  Marker _marker(LatLng point, IconData icon, Color color) => Marker(
        point: point,
        width: 42,
        height: 42,
        child: Icon(icon, color: color, size: 34),
      );

  @override
  Widget build(BuildContext context) {
    final route = _route;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ride Booking'),
        actions: [
          IconButton(
            tooltip: 'Ride history',
            onPressed: _showHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _defaultCenter,
                initialZoom: 12,
                onTap: (_, point) => _setMapPoint(point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.ridebookingapp',
                ),
                if (route != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route.points,
                        color: Theme.of(context).colorScheme.primary,
                        strokeWidth: 5,
                      ),
                    ],
                  ),
                MarkerLayer(markers: _markers),
                const RichAttributionWidget(
                  attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
                ),
              ],
            ),
          ),
          _bookingPanel(context),
        ],
      ),
    );
  }

  Widget _bookingPanel(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 380),
      child: Material(
        elevation: 8,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'pickup', label: Text('Pickup')),
                        ButtonSegment(value: 'destination', label: Text('Drop-off')),
                      ],
                      selected: {_searchTarget},
                      onSelectionChanged: (value) => setState(() {
                        _searchTarget = value.first;
                        _suggestions = [];
                      }),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Use current location as pickup',
                    onPressed: _busy ? null : _useCurrentLocation,
                    icon: const Icon(Icons.my_location),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _searchField(
                controller: _pickupController,
                label: 'Pickup location',
                icon: Icons.trip_origin,
                target: 'pickup',
              ),
              const SizedBox(height: 8),
              _searchField(
                controller: _destinationController,
                label: 'Where to?',
                icon: Icons.location_on_outlined,
                target: 'destination',
              ),
              if (_searching)
                const LinearProgressIndicator()
              else if (_suggestions.isNotEmpty)
                ..._suggestions.map(
                  (place) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.place_outlined),
                    title: Text(place.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => _selectPlace(place),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              if (_activeRide != null) ...[
                const Divider(),
                _rideStatusCard(context, _activeRide!),
              ] else if (_route != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${_route!.distanceKm.toStringAsFixed(1)} km • ${_route!.durationMinutes.round()} min • Tap a ride type for fare',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: _rideTypes.map((type) {
                    final selected = _rideType == type;
                    return ChoiceChip(
                      label: Text(type[0].toUpperCase() + type.substring(1)),
                      selected: selected,
                      onSelected: (_) async {
                        setState(() {
                          _rideType = type;
                          _quote = null;
                        });
                        await _getQuote();
                      },
                    );
                  }).toList(),
                ),
                if (_quote != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      'Estimated fare: ₹${_quote!['fare']}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _busy || _quote == null ? null : _bookRide,
                  icon: const Icon(Icons.local_taxi),
                  label: Text(_busy ? 'Please wait…' : 'Confirm ride'),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Search for locations or tap the map to set pickup and drop-off.',
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String target,
  }) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _searchAddress(target),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: IconButton(
          tooltip: 'Search $label',
          onPressed: _searching ? null : () => _searchAddress(target),
          icon: const Icon(Icons.search),
        ),
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _rideStatusCard(BuildContext context, Map<String, dynamic> ride) {
    final status = ride['status'] as String;
    final canCancel = status == 'pending' || status == 'accepted';
    final completed = status == 'completed' || status == 'cancelled';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Ride #${ride['id']} • ${status.replaceAll('_', ' ').toUpperCase()}'),
        Text('${ride['pickup_address']} → ${ride['destination_address']}'),
        Text('Fare ₹${ride['fare']} • ${ride['ride_type']}'),
        if (ride['driver_id'] != null)
          const Text('Driver assigned. Location refreshes every 5 seconds.'),
        if (canCancel)
          TextButton.icon(
            onPressed: _cancelRide,
            icon: const Icon(Icons.close),
            label: const Text('Cancel ride'),
          ),
        if (completed)
          TextButton(
            onPressed: () {
              _rideTimer?.cancel();
              setState(() {
                _activeRide = null;
                _driverLocation = null;
              });
            },
            child: const Text('Book another ride'),
          ),
      ],
    );
  }
}
