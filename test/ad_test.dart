import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spot365/components/ad_banner.dart';
import 'package:spot365/model/ad.dart';
import 'package:spot365/services/ad_service.dart';

void main(){
 test('ad model parses safe public fields and drops unsafe image',(){final ad=AppAd.fromJson({'id':4,'title':'Home','placement':'home_banner','destination_token':'4','image_url':'javascript:bad'});expect(ad.id,4);expect(ad.imageUrl,isNull);expect(()=>AppAd.fromJson({'id':'4'}),throwsFormatException);});
 test('no-ad and network failure return null',()async{final empty=AdService(client:MockClient((_)async=>http.Response('{"data":null}',200)));expect(await empty.fetch('home_banner','token'),isNull);final failed=AdService(client:MockClient((_)async=>throw Exception('offline')));expect(await failed.fetch('home_banner','token'),isNull);});
 testWidgets('banner tracks impression once and renders safely',(tester)async{var impressions=0;final client=MockClient((request)async{if(request.url.path.endsWith('/impression')){impressions++;return http.Response('{"recorded":true}',201);}return http.Response('{"data":{"id":7,"title":"House ad","body":"Safe copy","image_url":null,"button_text":"View","destination_token":"7","placement":"home_banner"}}',200);});await tester.pumpWidget(MaterialApp(home:AppAdBanner(placement:'home_banner',token:'token',service:AdService(client:client))));await tester.pumpAndSettle();expect(find.text('House ad'),findsOneWidget);expect(find.text('Sponsored'),findsOneWidget);expect(impressions,1);await tester.pump();expect(impressions,1);});
 test('click is tracked and unsafe server destination is suppressed',()async{var clicks=0;final service=AdService(client:MockClient((request)async{clicks++;return http.Response('{"recorded":true,"destination_url":"javascript:bad"}',200);}));final result=await service.click(const AppAd(id:1,title:'A',placement:'home_banner',destinationToken:'1'),'token','click-key-123456');expect(clicks,1);expect(result.destination,isNull);});
}
