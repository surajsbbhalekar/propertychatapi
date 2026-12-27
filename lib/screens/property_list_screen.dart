import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import '../ui/spot_mobile.dart';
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
import 'property_inquiry_list_screen.dart';
import 'group_join_requests.dart';

class PropertyListScreen extends StatefulWidget {
  final dynamic group;
  final String token;
  final VoidCallback? onClose;
  final bool embedded;

  const PropertyListScreen({super.key, required this.group, required this.token, this.embedded = false, this.onClose});

  @override
  State<PropertyListScreen> createState() => _PropertyListScreenState();
}

class _PropertyListScreenState extends State<PropertyListScreen> {
  final ScrollController _scrollController = ScrollController();
  final _input = TextEditingController();
  final _items = <Map<String,dynamic>>[];
  Timer? _timer;
  String? _cursor, _error, _sendId, _sendText;
  bool _loading = false, _sending = false, _loaded = false;
  int get groupId => int.parse(widget.group['id'].toString());
  int? myId;
  bool get isOwner => widget.group['is_my_group'] == 1 || widget.group['is_my_group'] == true;
  bool isMember = false;
  bool isCheckingMembership = true;
  bool isJoining = false;
  String? membershipStatus;
  @override
  void initState() {
    super.initState();
    _verifyMembership();
    authuserdata();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) { if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      if (isMember) { _refresh(); }
      else if (membershipStatus == 'pending' && !isJoining) { _verifyMembership(); }
    } });
  }

  Future<void> _verifyMembership() async {
    // Agar user khud owner hai toh wo by default member hai
    if (isOwner) {
      setState(() { isMember = true; isCheckingMembership = false; });
      _loadProperties();
      return;
    }

    // Service call to check membership
    final status = await PropertyService().getGroupMembershipStatus(widget.token, widget.group['id']);
    if (!mounted) return;
    setState(() {
      membershipStatus = status;
      isMember = status == 'approved';
      isCheckingMembership = false;
    });

    if (isMember) {
      _loadProperties();
    }
  }
  void authuserdata() async {
    final userData = await AuthApi.getAuthUser(widget.token);
    if (!mounted) return;
    // 1. Apni ID nikalein (SharedPreferences se ya jahan aapne save ki ho)
    //myId = userData?.id; // Make sure login ke waqt 'user_id' save kiya ho
    if (userData != null) {
      setState(() {
        // Brackets use karein kyunki userData ek Map<String, dynamic> hai
        myId = int.tryParse(userData['id'].toString());
      });
    }
  }
  void _loadProperties() {
    _refresh();
  }

  // Join Group Function
  Future<void> _handleJoin() async {
    setState(() => isJoining = true);
    final status = await PropertyService().joinGroup(widget.token, widget.group['id']);
    if (!mounted) return;
    setState(() {
      membershipStatus = status;
      isMember = status == 'approved';
      isJoining = false;
    });
    if (isMember) {
      _loadProperties();
    } else if (mounted && status == 'pending') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Join request sent. Waiting for owner approval.')),
      );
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
                if (widget.embedded) { widget.onClose?.call(); } else { navigator.pop(); }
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
                });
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
  bool get _mobile => !widget.embedded && !SpotLayout.desktop(MediaQuery.sizeOf(context).width);

  @override
  Widget build(BuildContext context) {
    if (isCheckingMembership) {
      return Scaffold(appBar: AppBar(title: Text(widget.group['name']?.toString() ?? 'Group')),
        body: const Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar:
      AppBar(
        automaticallyImplyLeading: !widget.embedded,
        titleSpacing: _mobile ? 0 : null,
        toolbarHeight: _mobile ? 62 : null,
        title: Row(children:[const CircleAvatar(child:Icon(Icons.groups_outlined)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.group['name']?.toString() ?? 'Group',overflow:TextOverflow.ellipsis),Text('${widget.group['members_count'] ?? 0} members · Property group',overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.labelSmall)]))]),
        actions: [
          if (widget.embedded) IconButton(tooltip: 'Close group', onPressed: widget.onClose, icon: const Icon(Icons.close)),
          if (isOwner && isMember && !_mobile) IconButton(tooltip: 'Add property', onPressed: () => _compose(), icon: const Icon(Icons.add_home_outlined)),
          if (isOwner)
            PopupMenuButton<String>(tooltip: 'Group actions', onSelected: (value) async {
              if (value == 'delete') _confirmDeleteGroup(context);
              if (value == 'requests') {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => GroupJoinRequestsScreen(groupId: groupId, token: widget.token)));
                if (context.mounted) context.read<GroupProvider>().refreshGroups(widget.token);
              }
            }, itemBuilder: (_) => const [
              PopupMenuItem(value: 'requests', child: Text('Join requests')),
              PopupMenuItem(value: 'delete', child: Text('Delete group')),
            ])
          else if (isMember)
            PopupMenuButton<String>(tooltip: 'Group actions', onSelected: (_) => _confirmLeaveDialog(context),
              itemBuilder: (_) => const [PopupMenuItem(value: 'leave', child: Text('Leave group'))]),
        ],
      ),
      //AppBar(title: Text(widget.group['name'])),


      body:isMember ? _buildPropertyList() : _buildJoinView()//_buildPropertyList(),
    );
  }


  Map<String,String> get _headers => {'Authorization':'Bearer ${widget.token}','Accept':'application/json','Content-Type':'application/json'};
  Future<Map<String,dynamic>> _request(String path,{Map<String,dynamic>? data,String? cursor}) async {
    final url=Uri.parse('${ApiUrls.baseUrl}/$path').replace(queryParameters:cursor==null?null:{'cursor':cursor});
    final response=await (data==null?http.get(url,headers:_headers):http.post(url,headers:_headers,body:jsonEncode(data))).timeout(const Duration(seconds:20));
    final raw=jsonDecode(response.body) as Map<String,dynamic>;
    if(response.statusCode>=300)throw Exception(raw['message']??'Request failed');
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
  Future<void> _send() async {
    final text=_input.text.trim();if(text.isEmpty||_sending)return;
    if(_sendText!=text){_sendId=_uuid();_sendText=text;}
    setState(()=>_sending=true);
    try {
      final raw=await _request('groups/$groupId/messages',data:{'message':text,'client_message_id':_sendId});
      if(!mounted)return;
      setState((){final row=Map<String,dynamic>.from(raw['data'] as Map);_items.removeWhere((r)=>_key(r)==_key(row));_items.insert(0,row);if(_input.text.trim()==text)_input.clear();_sendId=null;_sendText=null;});
      if(_scrollController.hasClients)_scrollController.animateTo(0,duration:const Duration(milliseconds:200),curve:Curves.easeOut);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Message not sent. Tap send to retry. ${e.toString()}')));}
    finally{if(mounted)setState(()=>_sending=false);}
  }
  Future<void> _compose([Map<String,dynamic>? property]) async {
    final result=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>PropertyComposeScreen(token:widget.token,group:Map<String,dynamic>.from(widget.group as Map),editing:property)));
    if(mounted&&result==true)await _refresh();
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
    final dark=Theme.of(context).brightness==Brightness.dark;
    final colors=Theme.of(context).colorScheme;
    return ColoredBox(color:SpotTheme.wall(context),child:SafeArea(top:false,child:Column(children:[
      if(_error!=null)ListTile(title:Text(_error!),trailing:TextButton(onPressed:()=>_refresh(),child:const Text('Retry'))),
      if(_loading&&!_loaded)const LinearProgressIndicator(),
      Expanded(child:_items.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(26),child:Text(_loaded?'No messages yet. Start the conversation.':'',textAlign:TextAlign.center))):ListView.builder(controller:_scrollController,reverse:true,padding:EdgeInsets.all(_mobile?10:12),itemCount:_items.length+1,itemBuilder:(context,i){
        if(i==_items.length)return _cursor==null?const SizedBox.shrink():Center(child:TextButton(onPressed:_loading?null:()=>_refresh(older:true),child:const Text('Load older messages')));
        final row=_items[i];
        final p=Map<String,dynamic>.from(row['data'] as Map);
        final date=DateTime.tryParse(row['created_at']?.toString()??'');
        final time=date==null?'':TimeOfDay.fromDateTime(date.toLocal()).format(context);
        final mine=p['is_mine']==true||(myId!=null&&p['user_id']?.toString()==myId.toString());
        final previousDate = i+1 < _items.length ? DateTime.tryParse(_items[i+1]['created_at']?.toString() ?? '') : null;
        Widget dated(Widget child) {
          if (!_mobile || date == null || SpotConversationDate.sameDay(date, previousDate)) return child;
          return Column(children: [SpotConversationDate(date: date), child]);
        }
        if(row['type']=='property'){
          return dated(Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:ConstrainedBox(constraints:BoxConstraints(maxWidth:_mobile?min(430.0,MediaQuery.sizeOf(context).width*.92):430),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Padding(padding:const EdgeInsets.fromLTRB(6,10,6,4),child:Text(mine?'You':p['owner']?['name']?.toString()??'Property owner',style:TextStyle(color:colors.primary,fontWeight:FontWeight.w600))),
            SpotPropertyCard(key:ValueKey(_key(row)),property:p),
            Wrap(spacing:4,children:[
              if(mine)...[TextButton.icon(onPressed:()=>_compose(p),icon:const Icon(Icons.edit_outlined),label:const Text('Edit')),TextButton(onPressed:()=>_delete(p),child:const Text('Delete')),TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PropertyInquiryListScreen(property:p,token:widget.token))),child:Text('Inquiries (${p['unique_inquiries_count']??0})'))]
              else ...[FilledButton.tonalIcon(onPressed:myId==null?null:()=>_inquiry(p),icon:const Icon(Icons.chat_outlined),label:const Text('Private inquiry')),IconButton(onPressed:()=>_save(p),icon:Icon(p['is_liked']==1||p['is_liked']==true?Icons.favorite:Icons.favorite_border),tooltip:'Wishlist')],
              Padding(padding:const EdgeInsets.all(12),child:Text(time,style:Theme.of(context).textTheme.labelSmall)),
            ]),
          ]))));
        }
        if (_mobile) return dated(SpotMessageBubble(message: p['message']?.toString() ?? '', mine: mine, time: time,
          sender: mine ? null : p['sender']?['name']?.toString() ?? 'Member'));
        return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(
          constraints:BoxConstraints(maxWidth:min(430.0,MediaQuery.sizeOf(context).width*.82)),margin:const EdgeInsets.symmetric(vertical:4),padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),
          decoration:BoxDecoration(color:mine?(dark?const Color(0xff265640):const Color(0xffd9f4e5)):colors.surface,borderRadius:BorderRadius.circular(14)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(!mine)Text(p['sender']?['name']?.toString()??'Member',style:TextStyle(color:colors.primary,fontWeight:FontWeight.w600)),
            Text(p['message']?.toString()??'',style:const TextStyle(fontSize:15)),
            Align(alignment:Alignment.centerRight,widthFactor:1,child:Text(time,style:Theme.of(context).textTheme.labelSmall)),
          ])));
      })),
      if (_mobile) SpotChatComposer(controller: _input, onSend: _send, sending: _sending, onAddProperty: isOwner ? () => _compose() : null)
      else Container(color:colors.surface,padding:const EdgeInsets.all(8),child:Row(children:[
        if (isOwner) IconButton(tooltip:'Add property',onPressed:()=>_compose(),icon:const Icon(Icons.add_home_outlined)),
        Expanded(child:TextField(controller:_input,maxLength:4000,minLines:1,maxLines:4,decoration:InputDecoration(hintText:'Type a message…',counterText:'',filled:true,border:OutlineInputBorder(borderRadius:BorderRadius.circular(24),borderSide:BorderSide.none)))),
        const SizedBox(width:6),IconButton.filled(onPressed:_sending?null:_send,tooltip:'Send message',style:IconButton.styleFrom(backgroundColor:const Color(0xff07684e),foregroundColor:Colors.white),icon:const Icon(Icons.send_rounded)),
      ])),
    ])));
  }
  @override void dispose(){_timer?.cancel();_input.dispose();_scrollController.dispose();super.dispose();}
  Widget _buildJoinView() {
    final scheme = Theme.of(context).colorScheme;
    final pending = membershipStatus == 'pending';
    return Center(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(radius: 44, backgroundColor: scheme.primaryContainer, child: Icon(Icons.group_add_outlined, size: 42, color: scheme.primary)),
            const SizedBox(height: 20),
            Text(pending ? "Join request pending" : "Join ${widget.group['name']}", textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text(pending ? "Your request is awaiting group owner approval." : "Join this group to browse property listings and start conversations.", textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: scheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              onPressed: isJoining || pending ? null : _handleJoin,
              child: isJoining
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(pending ? "Request sent" : "Join group", style: const TextStyle(fontSize: 16)),
            ),
            if (pending) TextButton(onPressed: _verifyMembership, child: const Text("Check approval status")),
          ],
        ),
      )),
    );
  }

}
