import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import '../ui/spot_mobile.dart';
import '../ui/chat_media.dart';
import '../model/chat_attachment.dart';
import '../ui/spot_theme.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../providers/group_provider.dart';
import '../providers/chat_provider.dart';
import '../services/api_urls.dart';
import '../services/auth_api.dart';
import '../services/property_service.dart';
import '../services/chat_service.dart';
import 'enquiry_chatbox.dart';
import 'property_compose_screen.dart';
import 'property_detail_screen.dart';
import 'property_inquiry_list_screen.dart';
import 'group_join_requests.dart';
import '../model/group_membership.dart';

typedef GroupTimelineLoader = Future<Map<String,dynamic>> Function(int groupId, String token, String? cursor);

class _GroupRequestError implements Exception {
  const _GroupRequestError(this.status, this.message);
  final int status;
  final String message;
  @override String toString()=>message;
}

class PropertyListScreen extends StatefulWidget {
  final dynamic group;
  final String token;
  final GroupTimelineLoader? timelineLoader;

  const PropertyListScreen({super.key, required this.group, required this.token, this.timelineLoader});

  @override
  State<PropertyListScreen> createState() => _PropertyListScreenState();
}

class _PropertyListScreenState extends State<PropertyListScreen> {
  final ScrollController _scrollController = ScrollController();
  final _input = TextEditingController();
  final _mediaService=ChatService();
  ChatAttachmentDraft? _attachment, _sendAttachment;
  bool _picking=false;
  final _items = <Map<String,dynamic>>[];
  Timer? _timer;
  String? _cursor, _error, _sendId, _sendText;
  bool _loading = false, _sending = false, _loaded = false;
  int get groupId => int.parse(widget.group['id'].toString());
  int? myId;
  bool isOwner = false;
  String? membershipError;
  bool get isRestricted => membershipStatus == 'blocked' || membershipStatus == 'rejected';
  int get pendingCount => int.tryParse(widget.group['pending_requests_count']?.toString() ?? '') ?? 0;
  bool isMember = false;
  bool isCheckingMembership = true;
  bool isJoining = false;
  String? membershipStatus;
  @override
  void initState() {
    super.initState();
    _verifyMembership();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) { if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      if (isMember && !isCheckingMembership) { _refresh(); }
    } });
  }

  Future<void> _verifyMembership() async {
    if (!mounted) return;
    setState(() { isCheckingMembership = true; membershipError = null; });
    try {
      // The authorized timeline response now includes viewer identity and role.
      // Approved members need just one request; legacy servers and unjoined
      // groups still use their authoritative membership endpoint.
      Map<String,dynamic>? first;
      try {
        first=await _request('groups/$groupId/timeline');
      } on _GroupRequestError catch (e) {
        if(e.status!=403)rethrow;
      }
      if(!mounted)return;
      final initial=first;
      final viewer=initial?['viewer'];
      final viewerId=viewer is Map?int.tryParse(viewer['id']?.toString()??''):null;
      if(initial!=null&&viewer is Map&&viewerId!=null&&viewerId>0&&
          viewer['membership_status']=='approved'&&viewer['is_owner'] is bool){
        setState((){
          myId=viewerId;isOwner=viewer['is_owner']==true;isMember=true;
          membershipStatus='approved';isCheckingMembership=false;
          _items..clear()..addAll((initial['data'] as List).whereType<Map<String,dynamic>>());
          _cursor=initial['next_cursor']?.toString();_loaded=true;_error=null;
        });
        return;
      }
      final user = await AuthApi.getAuthUser(widget.token).timeout(const Duration(seconds: 20));
      final membership = await PropertyService().getGroupMembership(widget.token, groupId);
      if (!mounted) return;
      final id = int.tryParse(user?['id']?.toString() ?? '');
      // The API role is authoritative. The creator ID also covers raw create responses.
      final owner = membership.isOwner || GroupMembership.owns(widget.group as Map, id);
      setState(() {
        myId = id;
        isOwner = owner;
        isMember = owner || membership.isMember;
        membershipStatus = owner ? 'approved' : membership.status;
        isCheckingMembership = false;
      });
      if (isMember) {
        if(initial!=null){
          setState((){_items..clear()..addAll((initial['data'] as List).whereType<Map<String,dynamic>>());
            _cursor=initial['next_cursor']?.toString();_loaded=true;_error=null;});
        }else{await _refresh();}
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isCheckingMembership = false;
          membershipError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _handleJoin() async {
    if (isJoining || isRestricted) return;
    setState(() { isJoining = true; membershipError = null; });
    try {
      final status = await PropertyService().joinGroup(widget.token, groupId);
      if (!mounted) return;
      setState(() { membershipStatus = status; isMember = status == 'approved'; });
      if (isMember) {
        unawaited(context.read<GroupProvider>().refreshGroups(widget.token));
        await _verifyMembership();
      }
    } catch (e) {
      if (mounted) setState(() => membershipError = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => isJoining = false);
    }
  }

  void _confirmDeleteGroup(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Entire Group?"),
        content: const Text("Warning: This will permanently delete all posts, images, and messages associated with this group. Are you sure you want to proceed?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              // API Call to delete group
              bool success = await PropertyService().deleteGroup(widget.token, widget.group['id']);
              if (success && context.mounted && mounted) {
                final groups = this.context.read<GroupProvider>();
                final navigator = Navigator.of(context);
                groups.initGroups(widget.token);
                navigator.pop();
                navigator.pop();
              }
            },
            child: const Text("Delete Everything", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  void _confirmLeaveDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Leave Group?"),
        content: const Text("Are you sure you want to leave this group?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(context);
              bool success = await PropertyService().leaveGroup(widget.token, widget.group['id']);
              if (success && mounted) {
                setState(() {
                  isMember = false;
                  membershipStatus = null;
                  _items.clear();
                  _loaded = false;
                  _cursor = null;
                });
                unawaited(this.context.read<GroupProvider>().refreshGroups(widget.token));
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text("You have left the group")),
                );
              }
            },
            child: const Text("Leave", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    if (isCheckingMembership) {
      return Scaffold(appBar: AppBar(title: Text(widget.group['name']?.toString() ?? 'Group')),
        body: const Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar:
      AppBar(
        titleSpacing: 0,
        toolbarHeight: 62,
        title: Row(children:[const CircleAvatar(child:Icon(Icons.groups_outlined)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.group['name']?.toString() ?? 'Group',overflow:TextOverflow.ellipsis),Text('${widget.group['members_count'] ?? 0} members · Property group',overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.labelSmall)]))]),
        actions: [
          if (isOwner)
            PopupMenuButton<String>(tooltip: 'Group actions', onSelected: (value) async {
              if (value == 'delete') _confirmDeleteGroup(context);
              if (value == 'requests') {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => GroupJoinRequestsScreen(groupId: groupId, token: widget.token)));
                if (context.mounted) context.read<GroupProvider>().refreshGroups(widget.token);
              }
            }, itemBuilder: (_) => [
              if (pendingCount > 0) PopupMenuItem(value: 'requests', child: Text('Join requests ($pendingCount)')),
              const PopupMenuItem(value: 'delete', child: Text('Delete group')),
            ])
          else if (isMember)
            PopupMenuButton<String>(tooltip: 'Group actions', onSelected: (_) => _confirmLeaveDialog(context),
              itemBuilder: (_) => const [PopupMenuItem(value: 'leave', child: Text('Leave group'))]),
        ],
      ),
      //AppBar(title: Text(widget.group['name'])),


      body: membershipError != null && !isMember && membershipStatus == null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_outlined, size: 36), const SizedBox(height: 12),
              Text(membershipError!, textAlign: TextAlign.center),
              TextButton(onPressed: _verifyMembership, child: const Text('Retry membership check')),
            ])))
          : isMember ? _buildPropertyList() : _buildJoinView(),
    );
  }


  Map<String,String> get _headers => {'Authorization':'Bearer ${widget.token}','Accept':'application/json','Content-Type':'application/json'};
  Future<Map<String,dynamic>> _request(String path,{Map<String,dynamic>? data,String? cursor}) async {
    if(data==null&&path=='groups/$groupId/timeline'&&widget.timelineLoader!=null){return widget.timelineLoader!(groupId,widget.token,cursor);}
    final url=Uri.parse('${ApiUrls.baseUrl}/$path').replace(queryParameters:cursor==null?null:{'cursor':cursor});
    final response=await (data==null?http.get(url,headers:_headers):http.post(url,headers:_headers,body:jsonEncode(data))).timeout(const Duration(seconds:20));
    final raw=jsonDecode(response.body) as Map<String,dynamic>;
    if(response.statusCode>=300)throw _GroupRequestError(response.statusCode,raw['message']?.toString()??'Request failed');
    return raw;
  }
  String _key(Map<String,dynamic> row)=>'${row['type']}:${row['id']}';
  Future<void> _refresh({bool older=false}) async {
    if(_loading || (older&&_cursor==null))return;
    setState(()=>_loading=true);
    try {
      final raw=await _request('groups/$groupId/timeline',cursor:older?_cursor:null);
      final page=(raw['data'] as List).whereType<Map<String,dynamic>>().toList();
      if(!mounted)return;
      setState((){
        final keys=page.map(_key).toSet();
        if(older){_items.addAll(page.where((r)=>!_items.any((p)=>_key(p)==_key(r))));_cursor=raw['next_cursor']?.toString();}
        else {
          final overlap=_items.indexWhere((r)=>keys.contains(_key(r)));
          final last=page.isEmpty?-1:_items.indexWhere((r)=>_key(r)==_key(page.last));
          final retain=overlap>=0&&last>=0&&_cursor!=null;
          final tail=retain?_items.skip(last+1).where((r)=>!keys.contains(_key(r))).toList():<Map<String,dynamic>>[];
          _items..clear()..addAll(page)..addAll(tail);
          if(!retain||tail.isEmpty)_cursor=raw['next_cursor']?.toString();
        }
        _loaded=true;_error=null;
      });
    }catch(e){if(mounted)setState(()=>_error=e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  String _uuid(){final random=Random.secure();final bytes=List.generate(16,(_)=>random.nextInt(256));bytes[6]=(bytes[6]&15)|64;bytes[8]=(bytes[8]&63)|128;final h=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';}
  Future<void> _pickAttachment()async{
    if(!isMember||_picking||_sending)return;
    _picking=true;
    try{
      final draft=await chooseChatAttachment(context);
      if(mounted&&draft!=null)setState(()=>_attachment=draft);
    }catch(e){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e is FormatException?e.message:'Could not select attachment. Try again.')));
    }finally{_picking=false;}
  }
  Future<void> _send() async {
    final text=_input.text.trim(),draft=_attachment;
    if((text.isEmpty&&draft==null)||_sending||!isMember)return;
    if(_sendText!=text||_sendAttachment!=draft||_sendId==null){_sendId=_uuid();_sendText=text;_sendAttachment=draft;}
    setState(()=>_sending=true);
    try {
      final raw=await _mediaService.sendTo(widget.token,'groups',groupId,text,_sendId!,attachment:draft);
      if(!mounted)return;
      setState((){
        final row=Map<String,dynamic>.from(raw['data'] as Map);
        _items.removeWhere((r)=>_key(r)==_key(row));_items.insert(0,row);
        if(_input.text.trim()==text)_input.clear();
        if(_attachment==draft)_attachment=null;
        _sendId=null;_sendText=null;_sendAttachment=null;
      });
      if(_scrollController.hasClients)_scrollController.animateTo(0,duration:const Duration(milliseconds:200),curve:Curves.easeOut);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Message not sent. Tap send to retry. ${e.toString()}')));}
    finally{if(mounted)setState(()=>_sending=false);}
  }
  Future<void> _compose([Map<String,dynamic>? property]) async {
    final result=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>PropertyComposeScreen(token:widget.token,group:Map<String,dynamic>.from(widget.group as Map),editing:property)));
    if(mounted&&result==true)await _refresh();
  }
  Future<void> _viewProperty(Map<String,dynamic> property, {required bool mine}) async {
    final id=int.tryParse(property['id'].toString());
    if(id==null)return;
    final inquiry=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>PropertyDetailScreen(
      propertyId:id,token:widget.token,showInquiry:!mine&&myId!=null)));
    if(mounted&&inquiry==true){await _inquiry(property);}
    else if(mounted&&mine){await _refresh();} // A detail-screen location edit may have changed the post.
  }
  Future<void> _inquiry(Map<String,dynamic> property) async {
    if(myId==null)return;
    try {
      final conversation=await ChatService().createConversation(widget.token,int.parse(property['id'].toString()));
      if(!mounted)return;
      await Navigator.push(context,MaterialPageRoute(builder:(_)=>ChangeNotifierProvider(create:(_)=>ChatProvider(),child:EnquiryChatbox(conversationId:conversation.id,propertyId:int.parse(property['id'].toString()),receiverId:int.parse(property['user_id'].toString()),myId:myId!,userName:property['owner']?['name']?.toString()??'Property owner',token:widget.token,propertyTitle:property['title']?.toString()))));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not open private inquiry. Try again.')));}
  }
  Future<void> _delete(Map<String,dynamic> property) async {
    final confirmed=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Delete property?'),content:Text(property['title']?.toString()??''),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Delete'))]));
    if(confirmed!=true||!mounted)return;
    if(await PropertyService().deleteProperty(int.parse(property['id'].toString()),widget.token)){if(mounted)await _refresh();}
    else if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not delete property.')));}
  }
  Future<void> _save(Map<String,dynamic> property) async {
    final r=await PropertyService().toggleWishlist(widget.token,int.parse(property['id'].toString()));
    if(mounted){if(r['success']==true){await _refresh();}else{ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not update wishlist.')));}}
  }
  Widget _buildPropertyList(){
    final colors=Theme.of(context).colorScheme;
    return ColoredBox(color:SpotTheme.wall(context),child:SafeArea(top:false,child:Column(children:[
      if(isOwner) Material(
        color: colors.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(children: [
            Expanded(child: Text('Your public group', style: TextStyle(color: colors.onSurfaceVariant, fontWeight: FontWeight.w600))),
            FilledButton.icon(onPressed: () => _compose(), icon: const Icon(Icons.add_home_outlined), label: const Text('Add property')),
          ]),
        ),
      ),
      if(_error!=null)ListTile(title:Text(_error!),trailing:TextButton(onPressed:()=>_refresh(),child:const Text('Retry'))),
      if(_loading&&!_loaded)const LinearProgressIndicator(),
      Expanded(child:_items.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(26),child:Column(mainAxisSize: MainAxisSize.min, children: [if (_loaded) ...[Icon(Icons.forum_outlined, size: 42, color: colors.onSurfaceVariant), const SizedBox(height: 12), Text(isOwner ? 'Your group is ready. Add the first property or start a conversation.' : 'No messages yet. Start the conversation.', textAlign: TextAlign.center), if (isOwner) TextButton.icon(onPressed: () => _compose(), icon: const Icon(Icons.add), label: const Text('Add first property'))]]))):ListView.builder(controller:_scrollController,reverse:true,padding:const EdgeInsets.all(10),itemCount:_items.length+1,itemBuilder:(context,i){
        if(i==_items.length)return _cursor==null?const SizedBox.shrink():Center(child:TextButton(onPressed:_loading?null:()=>_refresh(older:true),child:const Text('Load older messages')));
        final row=_items[i];
        final p=Map<String,dynamic>.from(row['data'] as Map);
        final date=DateTime.tryParse(row['created_at']?.toString()??'');
        final time=date==null?'':TimeOfDay.fromDateTime(date.toLocal()).format(context);
        final mine=p['is_mine']==true||(myId!=null&&p['user_id']?.toString()==myId.toString());
        final previousDate = i+1 < _items.length ? DateTime.tryParse(_items[i+1]['created_at']?.toString() ?? '') : null;
        Widget dated(Widget child) {
          if (date == null || SpotConversationDate.sameDay(date, previousDate)) return child;
          return Column(children: [SpotConversationDate(date: date), child]);
        }
        if(row['type']=='property'){
          return dated(Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:ConstrainedBox(constraints:BoxConstraints(maxWidth:min(430.0,MediaQuery.sizeOf(context).width*.92)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Padding(padding:const EdgeInsets.fromLTRB(6,10,6,4),child:Text(mine?'You':p['owner']?['name']?.toString()??'Property owner',style:TextStyle(color:colors.primary,fontWeight:FontWeight.w600))),
            SpotPropertyCard(key:ValueKey(_key(row)),property:p),
            Padding(padding:const EdgeInsets.only(bottom:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(
              onPressed:()=>_viewProperty(p,mine:mine),icon:const Icon(Icons.info_outline),label:const Text('View property details')))),
            Wrap(spacing:4,children:[
              if(mine)...[TextButton.icon(onPressed:()=>_compose(p),icon:const Icon(Icons.edit_outlined),label:const Text('Edit')),TextButton(onPressed:()=>_delete(p),child:const Text('Delete')),TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PropertyInquiryListScreen(property:p,token:widget.token))),child:Text('Inquiries (${p['unique_inquiries_count']??0})'))]
              else ...[FilledButton.tonalIcon(onPressed:myId==null?null:()=>_inquiry(p),icon:const Icon(Icons.chat_outlined),label:const Text('Private inquiry')),IconButton(onPressed:()=>_save(p),icon:Icon(p['is_liked']==1||p['is_liked']==true?Icons.favorite:Icons.favorite_border),tooltip:'Wishlist')],
              Padding(padding:const EdgeInsets.all(12),child:Text(time,style:Theme.of(context).textTheme.labelSmall)),
            ]),
          ]))));
        }
        final media=ChatAttachment.fromJson(p['attachment']);
        final messageId=int.tryParse(row['id']?.toString()??'');
        return dated(SpotMessageBubble(message: p['message']?.toString() ?? '', mine: mine, time: time,
          media:media==null||messageId==null?null:ChatMediaBubble(key:ValueKey('group:$groupId:$messageId'),attachment:media,
            load:()=>_mediaService.fetchAttachment(widget.token,'groups',groupId,messageId,media)),
          sender: mine ? null : p['sender']?['name']?.toString() ?? 'Member'));
      })),
      SpotChatComposer(controller: _input, onSend: _send, sending: _sending, onAddProperty: isOwner ? () => _compose() : null,
        onAttach:_pickAttachment,attachment:_attachment,onRemoveAttachment:()=>setState(()=>_attachment=null)),
    ])));
  }
  @override void dispose(){_timer?.cancel();_mediaService.client.close();_input.dispose();_scrollController.dispose();super.dispose();}
  Widget _buildJoinView() {
    final scheme = Theme.of(context).colorScheme;
    final restricted = isRestricted;
    return Center(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(radius: 44, backgroundColor: scheme.primaryContainer, child: Icon(Icons.group_add_outlined, size: 42, color: scheme.primary)),
            const SizedBox(height: 20),
            Text(restricted ? "Membership unavailable" : "Join ${widget.group['name']}", textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text(restricted ? "Your membership has been ${membershipStatus ?? 'restricted'}." : "This is a public group. Join instantly to view properties and chat.", textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: scheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              onPressed: isJoining || restricted ? null : _handleJoin,
              child: isJoining
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(restricted ? "Unavailable" : "Join group", style: const TextStyle(fontSize: 16)),
            ),
            if (membershipError != null) Text(membershipError!, textAlign: TextAlign.center, style: TextStyle(color: scheme.error)),
          ],
        ),
      )),
    );
  }

}
