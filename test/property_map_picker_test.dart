import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:spot365/elements/property_map_picker.dart';

void main() {
  testWidgets('an unselected map viewport cannot be saved as a property pin', (tester) async {
    await tester.pumpWidget(const MaterialApp(home:PropertyMapPicker(baseLayer:SizedBox.shrink())));
    await tester.pumpAndSettle();
    expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton,'Confirm Location')).onPressed,isNull);
    expect(tester.takeException(),isNull);
  });

  testWidgets('confirmed coordinates survive an unavailable reverse address lookup', (tester) async {
    Map<String,dynamic>? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(
      body:TextButton(onPressed:()async {
        result=await Navigator.push<Map<String,dynamic>>(context,MaterialPageRoute(builder:(_)=>PropertyMapPicker(
          initialPin:const LatLng(21.12,79.13),baseLayer:const SizedBox.shrink(),
          reverseLookup:(_)async=>throw Exception('Lookup unavailable'),
        )));
      },child:const Text('Pick')),
    ))));
    await tester.tap(find.text('Pick'));await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Location'));await tester.pumpAndSettle();
    expect(result?['latlng'],const LatLng(21.12,79.13));
    expect(result?['address'],'Location Picked');
    expect(tester.takeException(),isNull);
  });
}
