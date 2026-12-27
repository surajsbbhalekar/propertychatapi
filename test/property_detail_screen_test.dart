import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:spot365/screens/property_detail_screen.dart';
import 'package:spot365/elements/property_location_map.dart';

void main() {
  testWidgets('details show authorized backend fields and private inquiry action on a narrow phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:PropertyDetailScreen(propertyId:7,token:'test',showInquiry:true,
      mapBuilder:(pin,interactive)=>PropertyLocationMap(pin:pin,interactive:interactive,baseLayer:const SizedBox.shrink()),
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
    expect(find.text('Location'),findsOneWidget);
    expect(find.text('Sample street'),findsOneWidget);
    expect(find.text('Saved map pin · 21.10000, 79.10000'),findsOneWidget);
    expect(tester.getTopLeft(find.text('Location')).dy,lessThan(tester.getTopLeft(find.text('Property specifications')).dy));
    final preview=tester.widget<PropertyLocationMap>(find.byType(PropertyLocationMap));
    expect(preview.pin.latitude,21.1);
    expect(preview.pin.longitude,79.1);
    expect(preview.interactive,isFalse);
    expect(find.text('Open in Maps'),findsOneWidget);
    await tester.ensureVisible(find.text('Larger map'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Larger map'));
    await tester.pumpAndSettle();
    expect(find.text('Property location'),findsOneWidget);
    expect(tester.widget<PropertyLocationMap>(find.byType(PropertyLocationMap)).interactive,isTrue);
    expect(tester.takeException(),isNull);
  });
  testWidgets('address-only property does not invent a map pin', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320,740));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:PropertyDetailScreen(propertyId:9,token:'test',
      loader:(_,__)async=>{'title':'Plot','address':'Sample road','city':{'name':'Nagpur'},'pincode':'440001'})));
    await tester.pumpAndSettle();
    expect(find.text('Sample road'),findsOneWidget);
    expect(find.text('Map pin not saved. Search the supplied address to find the area.'),findsOneWidget);
    expect(find.text('Search address'),findsOneWidget);
    expect(find.text('Larger map'),findsNothing);
    expect(find.text('Add map pin'),findsNothing);
    expect(find.byType(PropertyLocationMap),findsNothing);
    expect(tester.takeException(),isNull);
  });

  testWidgets('owner repairs a legacy address-only listing and re-reads saved coordinates', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390,844));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    var reads=0, writes=0;
    var saved=false;
    await tester.pumpWidget(MaterialApp(home:PropertyDetailScreen(
      propertyId:9,token:'test',
      loader:(id,token)async {
        reads++;
        return {'id':id,'title':'Old listing','address':'Sample road','city':{'name':'Nagpur'},
          'can_edit_location':true,if(saved) 'latitude':'21.12',if(saved) 'longitude':'79.13'};
      },
      pinPicker:(context,location)async {
        expect(location.pin,isNull);
        expect(location.summary,'Sample road, Nagpur');
        return const LatLng(21.12,79.13);
      },
      pinSaver:(id,token,lat,lng)async {
        writes++;
        expect(id,9);expect(token,'test');
        expect(lat,21.12);expect(lng,79.13);
        saved=true;
      },
      mapBuilder:(pin,interactive)=>PropertyLocationMap(pin:pin,interactive:interactive,baseLayer:const SizedBox.shrink()),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Add map pin'),findsOneWidget);
    await tester.ensureVisible(find.text('Add map pin'));
    await tester.tap(find.text('Add map pin'));await tester.pumpAndSettle();
    expect(writes,1);expect(reads,2);
    expect(find.text('Saved map pin · 21.12000, 79.13000'),findsOneWidget);
    expect(find.text('Sample road'),findsOneWidget);
    expect(find.text('Change map pin'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });

  testWidgets('failed pin save does not invent a saved location', (tester) async {
    await tester.pumpWidget(MaterialApp(home:PropertyDetailScreen(propertyId:9,token:'test',
      loader:(_,__)async=>{'title':'Old listing','address':'Sample road','can_edit_location':true},
      pinPicker:(_,__)async=>const LatLng(21.12,79.13),
      pinSaver:(_,__,___,____)async=>throw Exception('Save failed'))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add map pin'));
    await tester.tap(find.text('Add map pin'));await tester.pumpAndSettle();
    expect(find.text('Save failed'),findsOneWidget);
    expect(find.text('Add map pin'),findsOneWidget);
    expect(find.byType(PropertyLocationMap),findsNothing);
  });

  test('location accepts numeric and string coordinates and rejects invalid pins', () {
    final location=PropertyLocationData.fromJson({
      'latitude':21.1,'longitude':'79.1','manual_locality_name':'Sample colony',
      'address':'Sample street','city':{'name':'Nagpur'},'district':{'name':'Nagpur'},
      'state':{'name':'Maharashtra'},'pincode':'440001',
    });
    expect(location.mapQuery,'21.1,79.1');
    expect(location.summary,'Sample street, Sample colony, Nagpur, Maharashtra, 440001');
    for(final coords in [
      {'latitude':'NaN','longitude':79},
      {'latitude':91,'longitude':79},
      {'latitude':21,'longitude':181},
      {'latitude':21},
      {'latitude':null,'longitude':null},
    ]) {
      expect(PropertyLocationData.fromJson(coords).pin,isNull);
    }
    expect(PropertyLocationData.fromJson({'address':'Sample street'}).mapQuery,'Sample street');
    expect(PropertyLocationData.fromJson({}).mapQuery,isNull);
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
