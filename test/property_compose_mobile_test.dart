import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/screens/property_compose_screen.dart';

void main() {
  testWidgets('mobile property form includes current web property types and location step', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: PropertyComposeScreen(token: 'test', group: {'id': 7, 'name': 'Public group'})));
    expect(find.text('Add property'), findsOneWidget);
    expect(find.text('Apartment'), findsOneWidget);
    expect(find.text('Villa'), findsOneWidget);
    expect(find.text('Plot'), findsOneWidget);
    expect(find.text('Commercial'), findsOneWidget);
    await tester.tap(find.text('Apartment'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Select on map'), findsOneWidget);
    expect(find.text('State *'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
