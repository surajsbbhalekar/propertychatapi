import 'dart:typed_data';

class ChatAttachment {
  static const mimeByExtension = <String,String>{
    'pdf':'application/pdf','jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/webp',
  };
  static const maxBytes = 10 * 1024 * 1024;
  final String name, mime;
  final int size;
  const ChatAttachment({required this.name,required this.mime,required this.size});
  bool get isImage => mime.startsWith('image/');
  String get format => isImage ? 'Photo' : 'PDF';
  String get sizeLabel => size >= 1024*1024 ? '${(size/(1024*1024)).toStringAsFixed(1)} MB' : '${(size/1024).ceil()} KB';

  static ChatAttachment? fromJson(dynamic value) {
    if(value is! Map)return null;
    final name=value['name']?.toString()??'';
    final mime=value['mime']?.toString()??'';
    final size=int.tryParse(value['size']?.toString()??'');
    if(name.isEmpty||!mimeByExtension.containsValue(mime)||size==null||size<=0)return null;
    return ChatAttachment(name:name,mime:mime,size:size);
  }
}

/// An explicitly selected file held only in memory until confirmation/retry.
class ChatAttachmentDraft {
  final ChatAttachment info;
  final Uint8List bytes;
  const ChatAttachmentDraft._(this.info,this.bytes);
  factory ChatAttachmentDraft.create(String filename,Uint8List bytes) {
    final name=filename.replaceAll('\\','/').split('/').last;
    final ext=name.split('.').last.toLowerCase();
    final mime=ChatAttachment.mimeByExtension[ext];
    if(bytes.isEmpty)throw const FormatException('Choose a non-empty file.');
    if(bytes.length>ChatAttachment.maxBytes)throw const FormatException('Choose a file up to 10 MB.');
    if(mime==null||!name.contains('.'))throw const FormatException('Choose a PDF, JPEG, PNG or WebP file.');
    return ChatAttachmentDraft._(ChatAttachment(name:name,mime:mime,size:bytes.length),bytes);
  }
}
