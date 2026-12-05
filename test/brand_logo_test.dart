import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrolens/screens/login_screen.dart';
import 'package:macrolens/widgets/app_brand.dart';
import 'package:macrolens/widgets/macrolens_logo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Bundled Canva logo PNG assets load cleanly from rootBundle', () async {
    final iconData = await rootBundle.load(MacroLensLogo.iconAsset);
    final logoData = await rootBundle.load(MacroLensLogo.stackedLogoAsset);

    expect(iconData.lengthInBytes, greaterThan(1000));
    expect(logoData.lengthInBytes, greaterThan(1000));

    // Verify PNG magic signature (89 50 4E 47).
    expect(iconData.buffer.asUint8List(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    expect(logoData.buffer.asUint8List(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });

  testWidgets('AppBrand and LoginScreen render custom MacroLensLogo',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AppBrand()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MacroLensLogo), findsOneWidget);
    expect(find.bySemanticsLabel('MacroLens logo'), findsOneWidget);
    expect(find.text('MacroLens'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(onContinue: (_) async {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MacroLensLogo), findsOneWidget);
    expect(find.text('Sign in to MacroLens'), findsOneWidget);
  });
}
