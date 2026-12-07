import 'package:material_ui/material_ui.dart';

import 'core/session.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/customer/screens/customer_home_screen.dart';
import 'features/driver/screens/driver_home_screen.dart';

class RideBookingApp extends StatelessWidget {
  const RideBookingApp({super.key});

  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Ride Booking',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF111827)),
        useMaterial3: true,
      ),
      home: const _SessionRouter(),
    );
  }
}

class _SessionRouter extends StatefulWidget {
  const _SessionRouter();

  @override
  State<_SessionRouter> createState() => _SessionRouterState();
}

class _SessionRouterState extends State<_SessionRouter> {
  void _signOut() {
    RideSession.instance.signOut();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final session = RideSession.instance;
    if (!session.isAuthenticated) {
      return LoginScreen(onAuthenticated: () => setState(() {}));
    }
    if (session.role == 'driver') {
      return DriverHomeScreen(onSignOut: _signOut);
    }
    return CustomerHomeScreen(onSignOut: _signOut);
  }
}
