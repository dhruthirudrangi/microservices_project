import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/session.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onAuthenticated});

  final VoidCallback onAuthenticated;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _vehicleType = TextEditingController();
  final _vehicleNumber = TextEditingController();
  final _session = RideSession.instance;
  String _role = 'customer';
  bool _isRegistering = false;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = _isRegistering
          ? await _session.api.post('/auth/register', {
              'name': _name.text.trim(),
              'email': _email.text.trim(),
              'password': _password.text,
              'role': _role,
              if (_role == 'driver') ...{
                'vehicle_type': _vehicleType.text.trim(),
                'vehicle_number': _vehicleNumber.text.trim(),
              },
            })
          : await _session.api.post('/auth/login', {
              'email': _email.text.trim(),
              'password': _password.text,
            });
      final body = RideSession.decodeObject(response.body);
      _session.signIn(body);
      if (_isRegistering && _role == 'driver') {
        try {
          await _session.api.post('/drivers/profile', {
            'vehicle_type': _vehicleType.text.trim(),
            'vehicle_number': _vehicleNumber.text.trim(),
          });
        } on Exception catch (error) {
          if (mounted) {
            setState(() => _error = 'Account created. Finish driver setup in the dashboard: $error');
          }
        }
      }
      if (mounted) widget.onAuthenticated();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'Unable to reach the API: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '$label is required';
    return null;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _vehicleType.dispose();
    _vehicleNumber.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDriver = _role == 'driver';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.local_taxi_rounded, size: 64),
                    const SizedBox(height: 12),
                    Text(
                      'Ride Booking',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isRegistering
                          ? 'Create your account to get moving'
                          : 'Your ride, your way',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'customer', label: Text('Customer')),
                        ButtonSegment(value: 'driver', label: Text('Driver')),
                      ],
                      selected: {_role},
                      onSelectionChanged: (value) =>
                          setState(() => _role = value.first),
                    ),
                    const SizedBox(height: 20),
                    if (_isRegistering) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => _required(value, 'Name'),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final required = _required(value, 'Email');
                        if (required != null) return required;
                        if (!value!.contains('@')) return 'Enter a valid email address';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final required = _required(value, 'Password');
                        if (required != null) return required;
                        if (_isRegistering && value!.length < 8) {
                          return 'Use at least 8 characters';
                        }
                        return null;
                      },
                    ),
                    if (_isRegistering && isDriver) ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _vehicleType,
                        decoration: const InputDecoration(
                          labelText: 'Vehicle type (e.g. Sedan)',
                          prefixIcon: Icon(Icons.directions_car_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => _isRegistering && isDriver
                            ? _required(value, 'Vehicle type')
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _vehicleNumber,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Vehicle number',
                          prefixIcon: Icon(Icons.confirmation_number_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => _isRegistering && isDriver
                            ? _required(value, 'Vehicle number')
                            : null,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _error!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isRegistering ? 'Create account' : 'Sign in'),
                    ),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => setState(() {
                                _isRegistering = !_isRegistering;
                                _error = null;
                              }),
                      child: Text(
                        _isRegistering
                            ? 'Already have an account? Sign in'
                            : 'New here? Create an account',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
