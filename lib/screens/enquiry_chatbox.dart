import 'dart:async';
import 'package:flutter/material.dart';
import '../ui/spot_mobile.dart';
import '../ui/chat_media.dart';
import '../model/chat_attachment.dart';
import '../ui/spot_theme.dart';
import '../services/chat_push_service.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';
import '../services/property_service.dart';
import 'property_detail_screen.dart';
import '../services/api_urls.dart';
import 'package:url_launcher/url_launcher.dart';

class EnquiryChatbox extends StatefulWidget {
  final int conversationId, propertyId, receiverId, myId;
  final String userName, token;
  final String? propertyTitle, thumbnailUrl;
  const EnquiryChatbox({super.key, required this.conversationId, required this.propertyId, required this.receiverId, required this.userName, required this.token, required this.myId, this.propertyTitle, this.thumbnailUrl});
  @override State<EnquiryChatbox> createState() => _EnquiryChatboxState();
}
class _EnquiryChatboxState extends State<EnquiryChatbox> with WidgetsBindingObserver {
  final input = TextEditingController();
  final scroll = ScrollController();
  late final ChatProvider chat;
  StreamSubscription<int>? _push;
  bool ready = false, _sending=false, _picking=false;
  ChatAttachmentDraft? _attachment;
  String? error;
  Map<String, dynamic>? _property;
  @override void initState() {
    super.initState();
    chat = context.read<ChatProvider>();
    _push = ChatPushService.instance.hints.listen(chat.pushHint);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) { _open(); _loadProperty(); } });
  }
  Future<void> _open() async {
    setState(() { ready = false; error = null; });
    try {
      await chat.open(widget.token, widget.conversationId);
      if (mounted) setState(() => ready = true);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not open this conversation. Please retry.');
    }
  }
  Future<void> _loadProperty() async {
    try {
      final property = await PropertyService().getPropertyDetail(widget.propertyId, widget.token);
      if (mounted) setState(() { _property = property; });
    } catch (_) {
      // A hidden or inaccessible property must not prevent access to chat history.
    }
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    chat.setForeground(state == AppLifecycleState.resumed);
  }
  @override void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _push?.cancel();
    chat.close();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }
  Future<void> _pickAttachment()async {
    if(!ready||_picking||_sending)return;
    _picking=true;
    try{
      final draft=await chooseChatAttachment(context);
      if(mounted&&draft!=null)setState(()=>_attachment=draft);
    }catch(e){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e is FormatException?e.message:'Could not select attachment. Try again.')));
    }finally{_picking=false;}
  }

  Future<void> _send() async {
    final text = input.text.trim(),draft=_attachment;
    if (!ready || _sending || (text.isEmpty&&draft==null)) return;
    setState((){_sending=true;_attachment=null;});
    input.clear();
    chat.textChanged('');
    try {await chat.send(text, widget.myId, '',attachment:draft);}
    finally{if(mounted)setState(()=>_sending=false);}
  }

  void _showProperty() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyDetailScreen(
      propertyId: widget.propertyId, token: widget.token,
    )));
  }

  Widget _propertyContext() {
    final scheme = Theme.of(context).colorScheme;
    return Material(color: scheme.surface, child: InkWell(
      onTap: _showProperty,
      child: Padding(padding: const EdgeInsets.fromLTRB(14, 9, 12, 9), child: Row(children: [
        Container(width: 36, height: 36,
          decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(9)),
          child: Icon(Icons.apartment_outlined, color: scheme.onPrimaryContainer, size: 21)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_property?['title']?.toString() ?? widget.propertyTitle ?? 'Property inquiry',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text('View property', style: TextStyle(fontSize: 11, color: scheme.primary)),
        ])),
        Icon(Icons.keyboard_arrow_up_rounded, color: scheme.primary),
      ])),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: SpotTheme.wall(context),
      appBar: AppBar(
        titleSpacing: 0, toolbarHeight: 62, backgroundColor: scheme.surface,
        title: Consumer<ChatProvider>(builder: (_, provider, __) => Row(children: [
          CircleAvatar(backgroundColor: scheme.primaryContainer, child: Text(
            widget.userName.isEmpty ? '?' : widget.userName.substring(0, 1).toUpperCase(),
            style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.userName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(provider.presenceLabel, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
          ])),
        ])),
      ),
      body: SafeArea(top: false, child: Column(children: [
        _propertyContext(),
        Divider(height: 1, color: scheme.outlineVariant),
        if (error != null) ListTile(title: Text(error!), trailing: TextButton(onPressed: _open, child: const Text('Retry'))),
        if (!ready && error == null) const LinearProgressIndicator(),
        Expanded(child: Consumer<ChatProvider>(builder: (_, provider, __) => ListView.builder(
          controller: scroll, padding: const EdgeInsets.all(10), reverse: true,
          itemCount: ready ? provider.messages.length + 1 : 0,
          itemBuilder: (_, index) {
            if (index == provider.messages.length) {
              return provider.olderCursor == null ? const SizedBox.shrink() :
                Center(child: TextButton(onPressed: () async { try { await provider.loadOlder(); } catch (_) {} },
                  child: const Text('Load older messages')));
            }
            final messageIndex = provider.messages.length - 1 - index;
            final message = provider.messages[messageIndex];
            final previous = messageIndex > 0 ? provider.messages[messageIndex - 1].createdAt : null;
            final date = message.createdAt;
            return Column(children: [
              if (date != null && !SpotConversationDate.sameDay(date, previous)) SpotConversationDate(date: date),
              SpotMessageBubble(message: message.message, mine: message.isMine,
                media: message.attachment==null?null:ChatMediaBubble(
                  key:ValueKey('private:${message.id??message.clientMessageId}'),attachment:message.attachment!,
                  draft:provider.pendingAttachment(message),load:message.id==null?null:()=>provider.service.fetchAttachment(
                    widget.token,'conversations',widget.conversationId,message.id!,message.attachment!)),
                time: date == null ? '' : TimeOfDay.fromDateTime(date.toLocal()).format(context),
                sending: message.state == 'sending',
                onRetry: message.state == 'failed' ? () => provider.retry(message) : null,
                deliveryIcon: message.isMine && message.state == 'sent' ?
                  (message.deliveredAt != null || message.readAt != null ? Icons.done_all : Icons.done) : null,
                deliveryColor: message.readAt != null ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ]);
          },
        ))),
        SpotChatComposer(controller: input, onChanged: chat.textChanged, enabled: ready, onSend: _send,
          sending:_sending,onAttach:_pickAttachment,attachment:_attachment,onRemoveAttachment:()=>setState(()=>_attachment=null)),
      ])),
    );
  }
}


class SpotPropertyCard extends StatefulWidget {
  final Map<String, dynamic>? property;
  final String? fallbackTitle;
  const SpotPropertyCard({super.key, this.property, this.fallbackTitle});
  @override State<SpotPropertyCard> createState() => SpotPropertyCardState();
}

class SpotPropertyCardState extends State<SpotPropertyCard> {
  final _pages = PageController();
  int _index = 0;

  String? _safeImage(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    try {
      final uri = Uri.tryParse(ApiUrls.domainbaseUrl)?.resolve(value);
      return uri != null && ApiUrls.allowsMedia(uri) ? uri.toString() : null;
    } on FormatException {
      return null;
    }
  }

  List<String> _images() {
    final raw = widget.property?['property_images'];
    final images = <String>{};
    if (raw is List) {
      for (final image in raw) {
        final safe = _safeImage(image is Map ? image['url'] : image);
        if (safe != null) images.add(safe);
      }
    }
    return images.toList();
  }

  Map<String,String> _previews() {
    final originals=widget.property?['property_images'];
    final previews=widget.property?['property_card_images'];
    final result=<String,String>{};
    if(originals is List&&previews is List){
      for(var i=0;i<originals.length&&i<previews.length;i++){
        final raw=originals[i], original=_safeImage(raw is Map?raw['url']:raw);
        final preview=_safeImage(previews[i]);
        if(original!=null&&preview!=null)result[original]=preview;
      }
    }
    return result;
  }

  Widget _cardPhoto(String original, Map<String,String> previews, Widget fallback) {
    final preview=previews[original]??original;
    return Image.network(preview,fit:BoxFit.cover,errorBuilder:(_,__,___)=>
      preview==original?fallback:Image.network(original,fit:BoxFit.cover,errorBuilder:(_,__,___)=>fallback));
  }

  @override void dispose() { _pages.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final property = widget.property;
    final title = property?['title']?.toString() ?? widget.fallbackTitle ?? '';
    if (title.isEmpty) return const SizedBox.shrink();
    final images = _images();
    final previews = _previews();
    final index = images.isEmpty ? 0 : _index.clamp(0, images.length - 1).toInt();
    final address = [property?['locality']?['name'], property?['city']?['name'], property?['district']?['name']].whereType<String>().toSet().join(', ');
    final location = address.isEmpty ? (property?['address']?.toString() ?? '') : address;
    final price = property?['price'];
    String money(dynamic value) {
      final n = double.tryParse(value?.toString() ?? '');
      if(n == null) return '';
      String compact(double v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
      if(n >= 10000000) return '₹${compact(n/10000000)} Cr';
      if(n >= 100000) return '₹${compact(n/100000)} Lac';
      return '₹${n.toStringAsFixed(0)}';
    }
    final type = property?['price_type'] == 'Monthly' ? ' / month' : '';
    final high = double.tryParse(property?['price_max']?.toString() ?? '');
    final low = double.tryParse(price?.toString() ?? '');
    final amount = '${money(price)}${high != null && low != null && high > low ? ' – ${money(high)}' : ''}$type';
    final latitude = double.tryParse(property?['latitude']?.toString() ?? '');
    final longitude = double.tryParse(property?['longitude']?.toString() ?? '');
    final hasLocation = latitude != null && longitude != null && latitude.isFinite && longitude.isFinite && latitude.abs() <= 90 && longitude.abs() <= 180;
    return Align(alignment: Alignment.centerLeft, child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Card(elevation: 0, color: scheme.surface, margin: const EdgeInsets.only(bottom: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17), side: BorderSide(color: scheme.outlineVariant)), child: Padding(
        padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (images.isNotEmpty) ...[
            ClipRRect(borderRadius: BorderRadius.circular(11), child: AspectRatio(aspectRatio: 16 / 9, child: Stack(fit: StackFit.expand, children: [
              PageView.builder(controller: _pages, itemCount: images.length, onPageChanged: (value) => setState(() => _index = value), itemBuilder: (_, i) => _cardPhoto(images[i],previews,ColoredBox(color: scheme.surfaceContainerHighest, child: const Center(child: Icon(Icons.home_outlined, size: 38))))),
              if (images.length > 1) Positioned(left: 4, top: 0, bottom: 0, child: Center(child: IconButton.filledTonal(onPressed:()=>_pages.animateToPage((index-1+images.length)%images.length,duration:const Duration(milliseconds:220),curve:Curves.easeOut),icon:const Icon(Icons.chevron_left)))),
              if (images.length > 1) Positioned(right: 4, top: 0, bottom: 0, child: Center(child: IconButton.filledTonal(onPressed:()=>_pages.animateToPage((index+1)%images.length,duration:const Duration(milliseconds:220),curve:Curves.easeOut),icon:const Icon(Icons.chevron_right)))),
              if (images.length > 1) Positioned(top: 8, right: 8, child: DecoratedBox(decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), child: Text('${index + 1} / ${images.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12))))),
            ]))),
            if (images.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  height: 52,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: images.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 7),
                    itemBuilder: (_, i) => Semantics(
                      button: true,
                      selected: i == index,
                      label: 'View photo ${i + 1}',
                      child: InkWell(
                        onTap: () {
                          if (_pages.hasClients) _pages.animateToPage(i, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 76,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            border: Border.all(color: i == index ? scheme.primary : scheme.outlineVariant),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: _cardPhoto(images[i],previews,const Icon(Icons.home_outlined)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 9),
          ],
          if(images.isEmpty) Container(height:100,width:double.infinity,decoration:BoxDecoration(color:scheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(10)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[const Icon(Icons.apartment_outlined,size:32),Text((property?['image_moderation'] is List && (property!['image_moderation'] as List).any((r)=>r is Map && ['pending','processing','manual_review'].contains(r['status'])))?'Photos under review':'No photos available',style:Theme.of(context).textTheme.labelSmall)])),
          const SizedBox(height:6),
          Text(title, style: TextStyle(color: scheme.onSurface, fontSize: 17, fontWeight: FontWeight.w700)),
          if (price != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(amount, style: TextStyle(color: scheme.primary, fontSize: 18, fontWeight: FontWeight.w800))),
          if (location.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Row(children:[const Icon(Icons.location_on_outlined,size:16),const SizedBox(width:4),Expanded(child:Text(location,style:TextStyle(color:scheme.onSurfaceVariant)))])),
          if(property != null) Wrap(spacing:12,runSpacing:5,children:[if(property['bedrooms']!=null) Text("${property['bedrooms']} BHK"),if(property['area']!=null)Text("${property['area']} ${property['area_type']??'Sq.Ft'}"),if(property['bathrooms']!=null)Text("${property['bathrooms']} baths"),if(property['possession']!=null)Text(property['possession'].toString().replaceAll('_',' ')),if(property['rera_status']!=null)Text('RERA: ${property['rera_status'].toString().replaceAll('_',' ')}')]),
          if (hasLocation) Padding(padding: const EdgeInsets.only(top: 8), child: TextButton.icon(onPressed: () async {
            final uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$latitude,$longitude'});
            try {
              if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
            } catch (_) { /* Show a safe user-facing failure below. */ }
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open location.')));
          }, icon: const Icon(Icons.location_on_outlined), label: const Text('View location'))),
        ]),
      )),
    ));
  }
}
