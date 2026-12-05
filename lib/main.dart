import 'package:flutter/material.dart';

import 'screens/app_shell_screen.dart';
import 'services/scanner_service.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const MacroLensApp());
}

class MacroLensApp extends StatelessWidget {
  const MacroLensApp({
    super.key,
    @visibleForTesting this.scannerService,
  });

  final ScannerService? scannerService;

  static final ThemeData _appTheme = buildAppTheme();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MacroLens',
      debugShowCheckedModeBanner: false,
      theme: _appTheme,
      home: AppShellScreen(scannerService: scannerService),
    );
  }
}
