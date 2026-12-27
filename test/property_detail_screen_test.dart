import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/screens/property_detail_screen.dart';

void main() {
  testWidgets('details show authorized backend fields and private inquiry action on a narrow phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:PropertyDetailScreen(propertyId:7,token:'test',showInquiry:true,
      loader:(id,token)async=>{
        'id':id,'title':'2 BHK Apartment','price':4500000,'price_max':5000000,'transaction_type':'buy',
        'property_type':'apartment','area':1200,'area_type':'Sq.Ft','bedrooms':2,'bathrooms':2,
        'kitchens':1,'balconies':1,'floor_number':0,'total_floors':5,'furnishing':'semi_furnished',
        'possession':'ready_to_move','rera_status':'registered','description':'Spacious apartment with parking.',
        'state':{'name':'Maharashtra'},'district':{'name':'Nagpur'},'city':{'name':'Nagpur'},
        'manual_locality_name':'Sample locality','address':'Sample street','pincode':'440001',
        'latitude':'21.1','longitude':'79.1','property_images':[],
      })));
    await tester.pumpAndSettle();
    expect(find.text('2 BHK Apartment'),findsOneWidget);
    expect(find.text('Kitchens'),findsOneWidget);
    expect(find.text('Ground floor'),findsOneWidget);
    expect(find.text('Sample locality'),findsOneWidget);
    expect(find.text('Spacious apartment with parking.'),findsOneWidget);
    expect(find.text('Private inquiry'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
  testWidgets('unavailable listing has no inquiry action and can retry', (tester) async {
    await tester.pumpWidget(MaterialApp(home:PropertyDetailScreen(propertyId:8,token:'test',showInquiry:true,
      loader:(_,__)async=>throw Exception('This property is no longer available to you.'))));
    await tester.pumpAndSettle();
    expect(find.text('This property is no longer available to you.'),findsOneWidget);
    expect(find.text('Retry'),findsOneWidget);
    expect(find.text('Private inquiry'),findsNothing);
  });
}
