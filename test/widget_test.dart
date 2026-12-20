import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:spot365/main.dart';
import 'package:spot365/providers/theme_provider.dart';
import 'package:spot365/screens/splash_screen.dart';

void main() {
  testWidgets('Spot365 root mounts the real splash screen', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: const MyApp(),
      ),
    );
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'Spot365');
    // Dispose before the startup timer resolves; it must be cancelled by the screen.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
