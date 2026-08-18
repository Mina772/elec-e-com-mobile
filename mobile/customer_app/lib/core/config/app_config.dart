/// Global application configuration.
///
/// The API base URL is injected at build time so no environment is hardcoded:
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api/v1
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    // Android emulator loopback by default; use device-reachable host in prod.
    defaultValue: 'http://10.0.2.2:5000/api/v1',
  );

  static const String appName = 'ElectroMart';
  static const String defaultCurrency = 'EGP';
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const int pageSize = 20;
}
