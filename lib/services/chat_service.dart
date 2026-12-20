import 'dart:convert';import 'package:http/http.dart' as http;import '../model/chat_message.dart';import '../model/conversation.dart';import 'api_urls.dart';
class ChatApiException implements Exception{final int status;ChatApiException(this.status);}
class ChatPage<T>{final List<T> items;final String? nextCursor;const ChatPage(this.items,this.nextCursor);}
class ChatSync {
  final List<ChatMessage> messages;
  final bool hasMore;
  final bool? online, typing;
  const ChatSync(this.messages, this.hasMore, this.online, this.typing);
}
class ChatService {final http.Client client;ChatService({http.Client? client}):client=client??http.Client();Map<String,String> h(String t)=>{'Authorization':'Bearer $t','Accept':'application/json','Content-Type':'application/json'};Future<Conversation> createConversation(String t,int propertyId)async{final r=await client.post(Uri.parse('${ApiUrls.baseUrl}/properties/$propertyId/conversations'),headers:h(t));final b=_body(r);return Conversation.fromJson(b['data']);}Future<ChatPage<Conversation>> conversations(String t,{String? cursor})async{final u=Uri.parse(ApiUrls.conversations).replace(queryParameters:cursor==null?null:{'cursor':cursor});final b=_body(await client.get(u,headers:h(t)));return ChatPage(((b['data'] as List?)??[]).whereType<Map<String,dynamic>>().map(Conversation.fromJson).toList(),b['next_cursor']?.toString());}Future<ChatPage<ChatMessage>> messages(String t,int id,{String? cursor})async{final u=Uri.parse('${ApiUrls.conversations}/$id/messages').replace(queryParameters:cursor==null?null:{'cursor':cursor});final b=_body(await client.get(u,headers:h(t)));return ChatPage(((b['data'] as List?)??[]).whereType<Map<String,dynamic>>().map(ChatMessage.fromJson).toList(),b['next_cursor']?.toString());}Future<ChatMessage> send(String t,int id,String message,String clientId)async{final b=_body(await client.post(Uri.parse('${ApiUrls.conversations}/$id/messages'),headers:h(t),body:jsonEncode({'message':message,'client_message_id':clientId})));return ChatMessage.fromJson(b['data']);}Future<void> read(String t,int id)async{_body(await client.patch(Uri.parse('${ApiUrls.conversations}/$id/read'),headers:h(t)));}Future<ChatSync> sync(String token,int id,{required int afterId,int? readThrough,bool typing=false}) async {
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
Map<String,dynamic> _body(http.Response r){if(r.statusCode<200||r.statusCode>=300)throw ChatApiException(r.statusCode);return jsonDecode(r.body) as Map<String,dynamic>;}}
