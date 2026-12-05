import 'scanner_service.dart';

/// Compile-time scanner configuration. Private values live in a git-ignored
/// build config file (`--dart-define-from-file=private_config.json`) and are
/// never rendered in the app UI.
class AppConfig {
  static const scannerUrl =
      String.fromEnvironment('MACROS_API_URL', defaultValue: '');
  static const scannerAccessToken =
      String.fromEnvironment('SCANNER_ACCESS_TOKEN', defaultValue: '');

  static ScannerService createScannerService() => ScannerService(
        endpoint: scannerUrl,
        accessToken: scannerAccessToken,
      );
}
