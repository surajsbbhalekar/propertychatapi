import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:spot365/main.dart';
import 'package:spot365/providers/auth_provider.dart';
import 'package:spot365/providers/language_provider.dart';
import 'package:spot365/providers/theme_provider.dart';
import 'package:spot365/screens/auth_screen.dart';
import 'package:spot365/screens/session_gate.dart';
import 'package:spot365/screens/splash_screen.dart';

void main() {
  testWidgets('Spot365 root uses the session gate, not the old splash', (tester) async {
    await tester.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ChangeNotifierProvider(create: (_) => AuthProvider()),
    ], child: const MyApp()));
    expect(find.byType(SessionGate), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'Spot365');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('Session resolution does not introduce a splash timer', (tester) async {
    final session = Completer<String?>();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ],
      child: MaterialApp(home: SessionGate(readToken: () => session.future)),
    ));
    expect(find.byType(SplashScreen), findsNothing);
    session.complete(null);
    await tester.pump();
    await tester.pump();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Log in or sign up'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
