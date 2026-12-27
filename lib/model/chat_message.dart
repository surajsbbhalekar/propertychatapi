import 'chat_attachment.dart';

class ChatMessage {
  final int? id;
  final int conversationId,senderId;
  final String senderName,message;
  final String? clientMessageId;
  final bool isMine,deletedForEveryone;
  final DateTime? deliveredAt,readAt,createdAt;
  final String state;
  final ChatAttachment? attachment;
  const ChatMessage({this.id,required this.conversationId,required this.senderId,required this.senderName,
    required this.message,this.clientMessageId,required this.isMine,this.deliveredAt,this.readAt,this.createdAt,
    this.state='sent',this.attachment,this.deletedForEveryone=false});

  factory ChatMessage.fromJson(Map<String,dynamic> j) {
    final s=j['sender'] is Map?j['sender'] as Map:<String,dynamic>{};
    final deleted=j['deleted_for_everyone']==true;
    return ChatMessage(id:j['id']==null?null:_int(j['id']),conversationId:_int(j['conversation_id']),
      senderId:_int(s['id']??j['sender_id']),senderName:s['name']?.toString()??'',
      message:deleted?'Message deleted':j['message']?.toString()??'',
      clientMessageId:j['client_message_id']?.toString(),isMine:j['is_mine']==true,
      deliveredAt:DateTime.tryParse(j['delivered_at']?.toString()??''),
      readAt:DateTime.tryParse(j['read_at']?.toString()??''),
      createdAt:DateTime.tryParse(j['created_at']?.toString()??''),
      attachment:deleted?null:ChatAttachment.fromJson(j['attachment']),deletedForEveryone:deleted);
  }
  ChatMessage copyWith({int? id,String? state})=>ChatMessage(id:id??this.id,conversationId:conversationId,
    senderId:senderId,senderName:senderName,message:message,clientMessageId:clientMessageId,isMine:isMine,
    deliveredAt:deliveredAt,readAt:readAt,createdAt:createdAt,state:state??this.state,
    attachment:attachment,deletedForEveryone:deletedForEveryone);
}
int _int(dynamic v)=>v is int?v:int.tryParse(v?.toString()??'')??0;
