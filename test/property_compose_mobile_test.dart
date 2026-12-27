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
    await tester.ensureVisible(find.text('Apartment'));
    await tester.tap(find.text('Apartment'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Select on map'), findsOneWidget);
    expect(find.text('State *'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('five-step editor separates pricing and specs at 320px and preserves previous fields', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home:PropertyComposeScreen(token:'test',group:{'id':7,'name':'Public group'},editing:{
      'id':4,'transaction_type':'buy','property_type':'apartment','price':4500000,'title':'Sample apartment','description':'Sample description',
      'state':{'id':1,'name':'Maharashtra'},'district':{'id':2,'name':'Nagpur'},'city':{'id':3,'name':'Nagpur'},
      'bedrooms':2,'bathrooms':1,'area':1000,'area_type':'Sq.Ft',
    })));
    expect(find.text('Step 1 of 5'),findsOneWidget);
    expect(tester.takeException(),isNull,reason:'Type screen must fit 320px');
    await tester.tap(find.text('Continue'));await tester.pumpAndSettle();
    expect(find.text('Step 2 of 5'),findsOneWidget);
    expect(tester.takeException(),isNull,reason:'Location screen must fit 320px');
    expect(find.text('Minimum price *'),findsNothing);
    await tester.tap(find.text('Continue'));await tester.pumpAndSettle();
    expect(find.text('Step 3 of 5'),findsOneWidget);
    expect(tester.takeException(),isNull,reason:'Budget screen must fit 320px');
    expect(find.text('Minimum price *'),findsOneWidget);
    expect(find.text('Bathrooms'),findsNothing);
    await tester.tap(find.text('Continue'));await tester.pumpAndSettle();
    expect(find.text('Step 4 of 5'),findsOneWidget);
    expect(tester.takeException(),isNull,reason:'Specifications screen must fit 320px');
    expect(find.text('Bathrooms'),findsOneWidget);
    expect(find.text('Furnishing'),findsOneWidget);
    await tester.tap(find.text('Continue'));await tester.pumpAndSettle();
    expect(find.text('Step 5 of 5'),findsOneWidget);
    expect(find.text('Listing preview'),findsOneWidget);
    expect(find.text('Save changes'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });

}
