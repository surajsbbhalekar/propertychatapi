import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../model/chat_attachment.dart';

/// Same formats and one-file limit as the private web attachment composer.
Future<ChatAttachmentDraft?> chooseChatAttachment(BuildContext context) async {
  final choice=await showModalBottomSheet<String>(context:context,showDragHandle:true,builder:(sheet)=>SafeArea(
    child:Column(mainAxisSize:MainAxisSize.min,children:[
      ListTile(leading:const Icon(Icons.attach_file),title:const Text('Choose PDF or image'),
        subtitle:const Text('PDF, JPG, PNG, WebP · up to 10 MB'),onTap:()=>Navigator.pop(sheet,'file')),
      ListTile(leading:const Icon(Icons.camera_alt_outlined),title:const Text('Take photo'),
        onTap:()=>Navigator.pop(sheet,'camera')),
    ]),
  ));
  if(choice==null||!context.mounted)return null;
  if(choice=='camera'){
    final file=await ImagePicker().pickImage(source:ImageSource.camera,imageQuality:85);
    if(file==null)return null;
    if(await file.length()>ChatAttachment.maxBytes)throw const FormatException('Choose a photo up to 10 MB.');
    return ChatAttachmentDraft.create(file.name,await file.readAsBytes());
  }
  final picked=await FilePicker.platform.pickFiles(type:FileType.custom,
    allowedExtensions:ChatAttachment.mimeByExtension.keys.toList(),allowMultiple:false,withData:false,withReadStream:true);
  if(picked==null||picked.files.isEmpty)return null;
  final file=picked.files.single;
  if(file.size>ChatAttachment.maxBytes)throw const FormatException('Choose a file up to 10 MB.');
  final available=file.bytes;
  if(available!=null)return ChatAttachmentDraft.create(file.name,available);
  final stream=file.readStream;
  if(stream==null)throw const FormatException('Could not read the selected file.');
  final bytes=BytesBuilder(copy:false);
  await for(final chunk in stream){
    if(bytes.length+chunk.length>ChatAttachment.maxBytes)throw const FormatException('Choose a file up to 10 MB.');
    bytes.add(chunk);
  }
  return ChatAttachmentDraft.create(file.name,bytes.takeBytes());
}

class ChatAttachmentPreview extends StatelessWidget {
  const ChatAttachmentPreview({super.key,required this.draft,this.onRemove});
  final ChatAttachmentDraft draft;
  final VoidCallback? onRemove;
  @override Widget build(BuildContext context) {
    final info=draft.info,c=Theme.of(context).colorScheme;
    return Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(
      color:c.surfaceContainerHighest,borderRadius:BorderRadius.circular(14)),
      child:Row(children:[
        SizedBox(width:50,height:50,child:ClipRRect(borderRadius:BorderRadius.circular(8),
          child:info.isImage?Image.memory(draft.bytes,fit:BoxFit.cover,cacheWidth:160,
            errorBuilder:(_,__,___)=>const Icon(Icons.broken_image_outlined)):Icon(Icons.picture_as_pdf_outlined,color:c.error,size:32))),
        const SizedBox(width:10),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(info.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600)),
          Text('${info.sizeLabel} · Ready to send',style:Theme.of(context).textTheme.bodySmall),
        ])),
        IconButton(tooltip:'Remove attachment',onPressed:onRemove,icon:const Icon(Icons.close)),
      ]),
    );
  }
}

/// Lazy, authenticated media display. Bytes are not put into a public URL or
/// stored on disk unless the user explicitly chooses Download.
class ChatMediaBubble extends StatefulWidget {
  const ChatMediaBubble({super.key,required this.attachment,this.draft,this.load});
  final ChatAttachment attachment;
  final ChatAttachmentDraft? draft;
  final Future<Uint8List> Function()? load;
  @override State<ChatMediaBubble> createState()=>_ChatMediaBubbleState();
}
class _ChatMediaBubbleState extends State<ChatMediaBubble> {
  Future<Uint8List>? _photo;
  bool _downloading=false;
  @override void initState(){super.initState();_prepare();}
  @override void didUpdateWidget(covariant ChatMediaBubble oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.draft!=widget.draft||oldWidget.attachment.name!=widget.attachment.name||
        oldWidget.attachment.size!=widget.attachment.size||oldWidget.attachment.mime!=widget.attachment.mime||
        (oldWidget.load==null)!=(widget.load==null)){_prepare();}
  }
  void _prepare(){
    _photo=null;
    if(widget.attachment.isImage&&widget.draft==null&&widget.load!=null)_photo=widget.load!();
  }
  Future<void> _download()async {
    if(_downloading||widget.load==null)return;
    setState(()=>_downloading=true);
    try{
      // Re-authorize on every explicit download, even if a preview is cached.
      final bytes=await widget.load!();
      if(!mounted)return;
      final name=widget.attachment.name.replaceAll('\\','/').split('/').last;
      await FilePicker.platform.saveFile(dialogTitle:'Save attachment',fileName:name,bytes:bytes);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not download attachment. ${e.toString()}')));}
    finally{if(mounted)setState(()=>_downloading=false);}
  }
  Widget _image(Uint8List bytes)=>ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.memory(bytes,
    width:240,height:180,fit:BoxFit.contain,cacheWidth:720,errorBuilder:(_,__,___)=>const SizedBox(
      height:70,child:Center(child:Icon(Icons.broken_image_outlined)))));
  @override Widget build(BuildContext context){
    final info=widget.attachment;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
      if(info.isImage)...[
        if(widget.draft!=null)_image(widget.draft!.bytes)
        else if(_photo!=null)FutureBuilder<Uint8List>(future:_photo,builder:(context,snapshot){
          if(snapshot.hasData)return _image(snapshot.data!);
          if(snapshot.hasError)return TextButton.icon(onPressed:()=>setState(_prepare),icon:const Icon(Icons.refresh),label:const Text('Retry photo'));
          return const SizedBox(width:200,height:100,child:Center(child:CircularProgressIndicator(strokeWidth:2)));
        })
        else const Icon(Icons.image_outlined,size:32),
      ],
      Row(mainAxisSize:MainAxisSize.min,children:[
        Icon(info.isImage?Icons.image_outlined:Icons.picture_as_pdf_outlined,size:23),
        const SizedBox(width:8),
        Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(info.name,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600)),
          Text('${info.format} · ${info.sizeLabel}',style:Theme.of(context).textTheme.bodySmall),
        ])),
      ]),
      if(widget.load!=null)TextButton.icon(onPressed:_downloading?null:_download,
        icon:_downloading?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.download_outlined),
        label:Text(info.isImage?'Download photo':'Download PDF')),
    ]);
  }
}
