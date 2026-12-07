# Flutter app

The Android app supports customer and driver accounts through the same sign-in and registration flow.

## Run on an Android emulator

Start Auth, Ride, Driver, and Gateway services as described in [`../backend/README.md`](../backend/README.md). Then:

```powershell
cd frontend
flutter pub get
flutter run --dart-define=GATEWAY_BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` points from the Android emulator to the development computer. For a physical phone, use the computer's reachable LAN address, for example `http://192.168.1.20:8000`, and allow the phone through the local firewall.

To build an APK for a physical phone with your own host address:

```powershell
flutter build apk --debug --dart-define=GATEWAY_BASE_URL=http://192.168.1.20:8000
```

The release build needs a production signing key. Use HTTPS rather than cleartext HTTP for a public or production deployment.

The app uses OpenStreetMap tiles, Nominatim address search, OSRM route geometry, and Android location permissions. Public OSM, Nominatim, and OSRM endpoints are for controlled development demos only; follow their usage policies.
