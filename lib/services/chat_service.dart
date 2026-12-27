import 'dart:convert';import 'dart:typed_data';import 'package:http_parser/http_parser.dart';import '../model/chat_attachment.dart';import 'package:http/http.dart' as http;import '../model/chat_message.dart';import '../model/conversation.dart';import 'api_urls.dart';
class ChatApiException implements Exception{final int status;final String? message;ChatApiException(this.status,[this.message]);@override String toString()=>message??'Chat request failed ($status).';}
class ChatPage<T>{final List<T> items;final String? nextCursor;const ChatPage(this.items,this.nextCursor);}
class ChatSync {
  final List<ChatMessage> messages;
  final bool hasMore;
  final bool? online, typing;
  const ChatSync(this.messages, this.hasMore, this.online, this.typing);
}
class ChatService {final http.Client client;ChatService({http.Client? client}):client=client??http.Client();Map<String,String> h(String t)=>{'Authorization':'Bearer $t','Accept':'application/json','Content-Type':'application/json'};Future<Conversation> createConversation(String t,int propertyId)async{final r=await client.post(Uri.parse('${ApiUrls.baseUrl}/properties/$propertyId/conversations'),headers:h(t));final b=_body(r);return Conversation.fromJson(b['data']);}Future<ChatPage<Conversation>> conversations(String t,{String? cursor})async{final u=Uri.parse(ApiUrls.conversations).replace(queryParameters:cursor==null?null:{'cursor':cursor});final b=_body(await client.get(u,headers:h(t)));return ChatPage(((b['data'] as List?)??[]).whereType<Map<String,dynamic>>().map(Conversation.fromJson).toList(),b['next_cursor']?.toString());}Future<ChatPage<ChatMessage>> messages(String t,int id,{String? cursor})async{final u=Uri.parse('${ApiUrls.conversations}/$id/messages').replace(queryParameters:cursor==null?null:{'cursor':cursor});final b=_body(await client.get(u,headers:h(t)));return ChatPage(((b['data'] as List?)??[]).whereType<Map<String,dynamic>>().map(ChatMessage.fromJson).toList(),b['next_cursor']?.toString());}Future<ChatMessage> send(String t,int id,String message,String clientId,{ChatAttachmentDraft? attachment})async{
  final b=await sendTo(t,'conversations',id,message,clientId,attachment:attachment);
  return ChatMessage.fromJson(b['data']);
}
Future<Map<String,dynamic>> sendTo(String token,String scope,int id,String message,String clientId,{ChatAttachmentDraft? attachment})async{
  if(!['conversations','groups'].contains(scope)||id<=0)throw ArgumentError('Invalid chat');
  final uri=Uri.parse('${ApiUrls.baseUrl}/$scope/$id/messages');
  if(attachment==null){
    return _body(await client.post(uri,headers:h(token),
      body:jsonEncode({'message':message,'client_message_id':clientId})).timeout(const Duration(seconds:25)));
  }
  final req=http.MultipartRequest('POST',uri);
  req.headers.addAll({'Authorization':'Bearer $token','Accept':'application/json'});
  req.fields.addAll({'message':message,'client_message_id':clientId});
  req.files.add(http.MultipartFile.fromBytes('attachment',attachment.bytes,
    filename:attachment.info.name,contentType:MediaType.parse(attachment.info.mime)));
  return _body(await http.Response.fromStream(await client.send(req).timeout(const Duration(seconds:60)))
    .timeout(const Duration(seconds:60)));
}

/// Fetch private media only using authenticated API paths, never public URLs
/// or token query strings. Bound response memory and verify the content type.
Future<Uint8List> fetchAttachment(String token,String scope,int chatId,int messageId,ChatAttachment attachment)async{
  if(!['conversations','groups'].contains(scope)||chatId<=0||messageId<=0)throw ArgumentError('Invalid attachment');
  final req=http.Request('GET',Uri.parse('${ApiUrls.baseUrl}/$scope/$chatId/messages/$messageId/attachment'))
    ..followRedirects=false;
  req.headers.addAll({'Authorization':'Bearer $token','Accept':attachment.mime});
  final res=await client.send(req).timeout(const Duration(seconds:25));
  final mime=res.headers['content-type']?.split(';').first.trim().toLowerCase();
  const max=16*1024*1024; // sanitized server photos can differ in size from the upload
  if(res.statusCode!=200||mime!=attachment.mime||(res.contentLength??0)>max){
    final subscription=res.stream.listen((_){});await subscription.cancel();
    throw ChatApiException(res.statusCode,'Attachment unavailable or invalid.');
  }
  final bytes=BytesBuilder(copy:false);
  await for(final chunk in res.stream.timeout(const Duration(seconds:25))){
    if(bytes.length+chunk.length>max)throw const FormatException('Attachment is too large.');
    bytes.add(chunk);
  }
  if(bytes.isEmpty)throw const FormatException('Attachment is empty.');
  return bytes.takeBytes();
}
Future<void> read(String t,int id)async{_body(await client.patch(Uri.parse('${ApiUrls.conversations}/$id/read'),headers:h(t)));}Future<ChatSync> sync(String token,int id,{required int afterId,int? readThrough,bool typing=false}) async {
  final b=_body(await client.post(Uri.parse('${ApiUrls.conversations}/$id/sync'),headers:h(token),body:jsonEncode({'after_id':afterId,if(readThrough!=null)'read_through_id':readThrough,'typing':typing})).timeout(const Duration(seconds: 15)));
  final d=b['data'] as Map<String,dynamic>;final peer=d['counterpart'] as Map<String,dynamic>?;
  return ChatSync(((d['messages'] as List?)??[]).whereType<Map<String,dynamic>>().map(ChatMessage.fromJson).toList(),d['has_more']==true,peer?['online'] as bool?,peer?['typing'] as bool?);
}
Future<void> heartbeat(String token) async {
  _body(await client.post(Uri.parse('${ApiUrls.baseUrl}/presence/heartbeat'),headers:h(token)).timeout(const Duration(seconds: 15)));
}
Future<void> approveLink(String token,String id,String scan) async {
  _body(await client.post(Uri.parse('${ApiUrls.baseUrl}/web-link/approve'),headers:h(token),body:jsonEncode({'id':id,'scan_secret':scan})).timeout(const Duration(seconds: 15)));
}
Future<int> registerDevice(String token,String fcm,String platform) async {
  final b=_body(await client.post(Uri.parse('${ApiUrls.baseUrl}/device-tokens'),headers:h(token),body:jsonEncode({'token':fcm,'platform':platform})).timeout(const Duration(seconds: 15)));
  return b['data']['id'] as int;
}
Map<String,dynamic> _body(http.Response r){if(r.statusCode<200||r.statusCode>=300){String? message;try{final raw=jsonDecode(r.body);if(raw is Map)message=raw['message']?.toString();}catch(_){}throw ChatApiException(r.statusCode,message);}return jsonDecode(r.body) as Map<String,dynamic>;}}
