import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spot365/model/chat_attachment.dart';
import 'package:spot365/model/chat_message.dart';
import 'package:spot365/providers/chat_provider.dart';
import 'package:spot365/services/chat_service.dart';
import 'package:spot365/services/realtime_service.dart';

void main(){
  final pdf=Uint8List.fromList(utf8.encode('%PDF-1.4\n%%EOF'));
  const info=ChatAttachment(name:'catalog.pdf',mime:'application/pdf',size:14);

  test('PDF, JPEG, PNG and WebP drafts validate size and metadata',(){
    for(final ext in ['pdf','jpg','jpeg','png','webp']){
      expect(ChatAttachmentDraft.create('sample.$ext',pdf).info.mime,ChatAttachment.mimeByExtension[ext]);
    }
    expect(()=>ChatAttachmentDraft.create('sample.svg',pdf),throwsFormatException);
    expect(()=>ChatAttachmentDraft.create('sample.pdf',Uint8List(0)),throwsFormatException);
    expect(()=>ChatAttachmentDraft.create('sample.pdf',Uint8List(ChatAttachment.maxBytes+1)),throwsFormatException);
    expect(ChatMessage.fromJson({'id':3,'deleted_for_everyone':true,'attachment':{'name':'catalog.pdf','mime':'application/pdf','size':14}}).attachment,isNull);
  });

  test('private attachment retries preserve the original file and client message id',()async{
    var attempts=0;
    String? original;
    final client=MockClient((request)async{
      if(request.method=='GET')return http.Response(jsonEncode({'data':[]}),200);
      if(request.url.path.endsWith('/sync'))return http.Response(jsonEncode({'data':{'messages':[],'has_more':false}}),200);
      expect(request.url.path,endsWith('/conversations/7/messages'));
      expect(request.headers['authorization'],'Bearer token');
      expect(request.headers['content-type'],startsWith('multipart/form-data'));
      expect(request.body,contains('name="attachment"'));
      expect(request.body,contains('filename="catalog.pdf"'));
      expect(request.body,contains('%PDF-1.4'));
      final id=RegExp(r'name="client_message_id"\r?\n\r?\n([^\r\n]+)').firstMatch(request.body)!.group(1);
      if(attempts++==0){original=id;return http.Response('{}',500);}
      expect(id,original);
      return http.Response(jsonEncode({'data':{'id':9,'conversation_id':7,'sender':{'id':1,'name':'Me'},
        'message':'','is_mine':true,'client_message_id':id,'attachment':{'name':'catalog.pdf','mime':'application/pdf','size':14}}}),201);
    });
    final provider=ChatProvider(service:ChatService(client:client),realtime:RealtimeService());
    addTearDown(provider.dispose);
    await provider.open('token',7);
    await provider.send('',1,'Me',attachment:ChatAttachmentDraft.create('catalog.pdf',pdf));
    expect(provider.messages.single.state,'failed');
    expect(provider.pendingAttachment(provider.messages.single),isNotNull);
    await provider.retry(provider.messages.single);
    expect(provider.messages.single.id,9);
    expect(provider.messages.single.attachment?.name,'catalog.pdf');
    expect(provider.pendingAttachment(provider.messages.single),isNull);
    expect(attempts,2);
  });

  test('group upload and both attachment downloads use exact authenticated routes',()async{
    final client=MockClient((request)async{
      expect(request.headers['authorization'],'Bearer token');
      expect(request.url.query,isEmpty);
      if(request.method=='POST'){
        expect(request.url.path,endsWith('/groups/7/messages'));
        expect(request.body,contains('name="attachment"'));
        expect(request.body,contains('Front view'));
        return http.Response(jsonEncode({'data':{'id':3,'type':'message'}}),201);
      }
      expect(request.url.path,anyOf(endsWith('/groups/7/messages/3/attachment'),endsWith('/conversations/7/messages/3/attachment')));
      return http.Response.bytes(pdf,200,headers:{'content-type':'application/pdf'});
    });
    final service=ChatService(client:client);
    addTearDown(client.close);
    final result=await service.sendTo('token','groups',7,'Front view','retry-id',attachment:ChatAttachmentDraft.create('catalog.pdf',pdf));
    expect(result['data']['id'],3);
    expect(await service.fetchAttachment('token','groups',7,3,info),pdf);
    expect(await service.fetchAttachment('token','conversations',7,3,info),pdf);
  });

  test('invalid attachment response is rejected instead of displayed or downloaded',()async{
    final client=MockClient((_)async=>http.Response('<html>Forbidden</html>',200,headers:{'content-type':'text/html'}));
    addTearDown(client.close);
    await expectLater(ChatService(client:client).fetchAttachment('token','groups',7,3,info),throwsA(isA<ChatApiException>()));
  });
}
