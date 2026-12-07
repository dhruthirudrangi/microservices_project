class ApiConstants {
  static const String gatewayBaseUrl = String.fromEnvironment(
    'GATEWAY_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
}
