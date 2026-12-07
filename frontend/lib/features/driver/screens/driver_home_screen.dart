import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location_service.dart';
import '../../../core/session.dart';
import '../../maps/models/place.dart';
import '../../maps/services/maps_service.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key, required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  static const _defaultCenter = LatLng(12.9716, 77.5946);
  final _session = RideSession.instance;
  final _maps = MapsService();
  final _mapController = MapController();
  final _vehicleTypeController = TextEditingController();
  final _vehicleNumberController = TextEditingController();
  List<dynamic> _requests = [];
  List<dynamic> _rides = [];
  Map<String, dynamic>? _profile;
  LatLng? _location;
  List<LatLng> _routePoints = [];
  bool _online = false;
  bool _simulating = false;
  bool _loading = true;
  String? _error;
  Timer? _refreshTimer;
  Timer? _simulationTimer;
  int _simulationIndex = 0;

  Map<String, dynamic>? get _activeRide {
    for (final item in _rides) {
      final ride = item as Map<String, dynamic>;
      if (ride['status'] == 'accepted' ||
          ride['status'] == 'arrived' ||
          ride['status'] == 'in_progress') {
        return ride;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _refreshTimer = Timer.periodic(const Duration(seconds: 8), (_) async {
      await _loadDashboard();
      if (_activeRide != null && !_simulating) await _updateLocation();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _simulationTimer?.cancel();
    _vehicleTypeController.dispose();
    _vehicleNumberController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    try {
      final profileResponse = await _session.api.get('/drivers/profile');
      final historyResponse = await _session.api.get('/rides/history');
      final profile = RideSession.decodeObject(profileResponse.body);
      final rides = RideSession.decodeList(historyResponse.body);
      final requests = _online
          ? RideSession.decodeList(
              (await _session.api.get('/drivers/requests')).body,
            )
          : <dynamic>[];
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _rides = rides;
        _requests = requests;
        _online = profile['is_available'] as bool? ?? false;
        _loading = false;
        _error = null;
      });
      await _updateActiveRoute();
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _updateActiveRoute() async {
    final active = _activeRide;
    final current = _location ?? _defaultCenter;
    if (active == null) return;
    final targetIsPickup = active['status'] == 'accepted';
    final targetLatitude = targetIsPickup
        ? (active['pickup_latitude'] as num).toDouble()
        : (active['destination_latitude'] as num).toDouble();
    final targetLongitude = targetIsPickup
        ? (active['pickup_longitude'] as num).toDouble()
        : (active['destination_longitude'] as num).toDouble();
    final targetAddress = targetIsPickup
        ? active['pickup_address'] as String
        : active['destination_address'] as String;
    try {
      final route = await _maps.route(
        _place('Driver', current.latitude, current.longitude),
        _place(targetAddress, targetLatitude, targetLongitude),
      );
      if (mounted) setState(() => _routePoints = route.points);
    } on Exception {
      if (mounted) setState(() => _routePoints = []);
    }
  }

  Place _place(String name, double latitude, double longitude) =>
      Place(name: name, latitude: latitude, longitude: longitude);

  Future<LatLng?> _readLocation() async {
    try {
      return await LocationService.currentLocation();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Location unavailable: $error');
      return null;
    }
  }

  Future<void> _toggleAvailability(bool value) async {
    if (_profile == null) return;
    setState(() => _loading = true);
    final current = value ? await _readLocation() : null;
    try {
      final response = await _session.api.put('/drivers/availability', {
        'is_available': value,
        if (current != null) 'latitude': current.latitude,
        if (current != null) 'longitude': current.longitude,
      });
      final profile = RideSession.decodeObject(response.body);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _online = profile['is_available'] as bool;
        if (current != null) _location = current;
        _loading = false;
      });
      await _loadDashboard();
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _createProfile() async {
    if (_vehicleTypeController.text.trim().isEmpty ||
        _vehicleNumberController.text.trim().isEmpty) {
      setState(() => _error = 'Enter your vehicle type and registration number.');
      return;
    }
    try {
      final response = await _session.api.post('/drivers/profile', {
        'vehicle_type': _vehicleTypeController.text.trim(),
        'vehicle_number': _vehicleNumberController.text.trim(),
      });
      if (mounted) {
        setState(() {
          _profile = RideSession.decodeObject(response.body);
          _error = null;
        });
      }
      await _loadDashboard();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _updateLocation() async {
    final current = await _readLocation();
    if (current == null || !mounted) return;
    _location = current;
    try {
      await _session.api.put('/drivers/availability', {
        'is_available': _online,
        'latitude': current.latitude,
        'longitude': current.longitude,
      });
      final ride = _activeRide;
      if (ride != null) {
        await _session.api.post('/rides/${ride['id']}/location', {
          'latitude': current.latitude,
          'longitude': current.longitude,
        });
      }
      await _updateActiveRoute();
      if (mounted) setState(() {});
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Could not update driver location: $error');
    }
  }

  Future<void> _toggleSimulation() async {
    if (_simulating) {
      _simulationTimer?.cancel();
      setState(() => _simulating = false);
      return;
    }
    final ride = _activeRide;
    if (ride == null) return;
    if (_routePoints.isEmpty) await _updateActiveRoute();
    if (_routePoints.isEmpty) {
      setState(() => _error = 'Unable to build a route for the movement demo.');
      return;
    }
    setState(() {
      _simulationIndex = 0;
      _simulating = true;
      _location = _routePoints.first;
    });
    _simulationTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _sendSimulatedLocation(),
    );
    await _sendSimulatedLocation();
  }

  Future<void> _sendSimulatedLocation() async {
    final ride = _activeRide;
    if (ride == null || _routePoints.isEmpty) return;
    final point = _routePoints[_simulationIndex];
    try {
      await _session.api.put('/drivers/availability', {
        'is_available': _online,
        'latitude': point.latitude,
        'longitude': point.longitude,
      });
      await _session.api.post('/rides/${ride['id']}/location', {
        'latitude': point.latitude,
        'longitude': point.longitude,
      });
      if (!mounted) return;
      setState(() => _location = point);
      if (_simulationIndex < _routePoints.length - 1) {
        _simulationIndex++;
      } else {
        _simulationTimer?.cancel();
        setState(() => _simulating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ride['status'] == 'accepted'
                  ? 'Driver movement simulation reached pickup'
                  : 'Driver movement simulation reached destination',
            ),
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _simulating = false;
          _error = 'Movement simulation failed: $error';
        });
      }
      _simulationTimer?.cancel();
    }
  }

  Future<void> _acceptRide(int rideId) async {
    try {
      await _session.api.post('/drivers/requests/$rideId/accept');
      await _loadDashboard();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Could not accept ride: $error');
    }
  }

  Future<void> _rejectRide(int rideId) async {
    try {
      await _session.api.post('/drivers/requests/$rideId/reject');
      await _loadDashboard();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Could not decline ride: $error');
    }
  }

  Future<void> _advanceRide(Map<String, dynamic> ride) async {
    final status = ride['status'] as String;
    final next = switch (status) {
      'accepted' => 'arrived',
      'arrived' => 'in_progress',
      'in_progress' => 'completed',
      _ => null,
    };
    if (next == null) return;
    try {
      await _session.api.post('/rides/${ride['id']}/status', {'status': next});
      if (next != 'completed') await _updateLocation();
      await _loadDashboard();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Could not update trip: $error');
    }
  }

  Future<void> _showEarnings() async {
    try {
      final response = await _session.api.get('/rides/history');
      final rides = RideSession.decodeList(response.body);
      final completed = rides
          .where((item) => (item as Map<String, dynamic>)['status'] == 'completed')
          .cast<Map<String, dynamic>>()
          .toList();
      final earnings = completed.fold<double>(
        0,
        (sum, ride) => sum + (ride['fare'] as num).toDouble(),
      );
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: 320,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Trip history • ₹${earnings.toStringAsFixed(2)} earned',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Expanded(
                  child: completed.isEmpty
                      ? const Center(child: Text('No completed trips yet'))
                      : ListView(
                          children: completed.map((ride) {
                            return ListTile(
                              leading: const Icon(Icons.check_circle_outline),
                              title: Text('${ride['pickup_address']} → ${ride['destination_address']}'),
                              trailing: Text('₹${ride['fare']}'),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeRide = _activeRide;
    final markers = <Marker>[
      if (_location != null)
        Marker(
          point: _location!,
          width: 42,
          height: 42,
          child: const Icon(Icons.local_taxi, color: Colors.blue, size: 34),
        ),
      if (activeRide != null)
        Marker(
          point: LatLng(
            (activeRide['pickup_latitude'] as num).toDouble(),
            (activeRide['pickup_longitude'] as num).toDouble(),
          ),
          width: 42,
          height: 42,
          child: const Icon(Icons.trip_origin, color: Colors.green, size: 34),
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver dashboard'),
        actions: [
          IconButton(
            tooltip: 'Trip history and earnings',
            onPressed: _showEarnings,
            icon: const Icon(Icons.receipt_long),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadDashboard,
            icon: const Icon(Icons.refresh),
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
            flex: 5,
            child: FlutterMap(
              mapController: _mapController,
              options: const MapOptions(initialCenter: _defaultCenter, initialZoom: 12),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.ridebookingapp',
                ),
                if (_routePoints.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        color: Theme.of(context).colorScheme.primary,
                        strokeWidth: 5,
                      ),
                    ],
                  ),
                MarkerLayer(markers: markers),
                const RichAttributionWidget(
                  attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: SwitchListTile(
                    title: Text(_online ? 'You are online' : 'You are offline'),
                    subtitle: Text(
                      _profile == null
                          ? 'Loading driver profile…'
                          : '${_profile!['vehicle_type']} • ${_profile!['vehicle_number']}',
                    ),
                    value: _online,
                    onChanged: _loading || _profile == null
                        ? null
                        : _toggleAvailability,
                    secondary: Icon(_online ? Icons.wifi : Icons.wifi_off),
                  ),
                ),
                if (_profile == null) _profileSetupCard(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                if (activeRide != null)
                  _activeRideCard(activeRide)
                else ...[
                  Text('Ride requests', style: Theme.of(context).textTheme.titleLarge),
                  if (!_online)
                    const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Go online to receive ride requests.'),
                    )
                  else if (_requests.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Waiting for nearby requests…'),
                    )
                  else
                    ..._requests.map((item) => _requestCard(item as Map<String, dynamic>)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileSetupCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Complete your driver profile',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            TextField(
              controller: _vehicleTypeController,
              decoration: const InputDecoration(
                labelText: 'Vehicle type',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _vehicleNumberController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Vehicle number',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _createProfile,
              child: const Text('Save driver profile'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _requestCard(Map<String, dynamic> ride) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${ride['ride_type']} • ${ride['distance_km']} km • ₹${ride['fare']}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('Pickup: ${ride['pickup_address']}'),
            Text('Drop-off: ${ride['destination_address']}'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _rejectRide(ride['id'] as int),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _acceptRide(ride['id'] as int),
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _activeRideCard(Map<String, dynamic> ride) {
    final status = ride['status'] as String;
    final buttonLabel = switch (status) {
      'accepted' => 'I have arrived',
      'arrived' => 'Start trip',
      'in_progress' => 'Complete trip',
      _ => 'Trip complete',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Active ride #${ride['id']} • ${status.replaceAll('_', ' ')}'),
            const SizedBox(height: 6),
            Text('Pickup: ${ride['pickup_address']}'),
            Text('Destination: ${ride['destination_address']}'),
            Text('Passenger fare: ₹${ride['fare']}'),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _toggleSimulation,
              icon: Icon(_simulating ? Icons.stop : Icons.play_arrow),
              label: Text(
                _simulating ? 'Stop movement demo' : 'Simulate driver movement',
              ),
            ),
            FilledButton(
              onPressed: () => _advanceRide(ride),
              child: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}
