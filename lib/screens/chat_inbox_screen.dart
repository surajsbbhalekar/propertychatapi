import 'dart:async';
import 'package:flutter/material.dart';
import '../services/chat_push_service.dart';
import 'link_web_device_screen.dart';
import 'package:provider/provider.dart';
import '../helper/authtokenuser.dart';
import '../model/conversation.dart';
import '../providers/chat_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/auth_screen.dart';
import '../services/auth_api.dart';
import '../services/chat_service.dart';
import 'announcements_screen.dart';
import 'enquiry_chatbox.dart';
import 'property_list_screen.dart';
import '../providers/group_provider.dart';

class ChatInboxScreen extends StatefulWidget {
  const ChatInboxScreen({super.key});
  @override
  State<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends State<ChatInboxScreen> {
  final _service = ChatService();
  final _search = TextEditingController();
  final _rows = <Conversation>[];
  String? _token, _cursor;
  int? _myId;
  bool _busy = false;
  StreamSubscription<int>? _push;
  Timer? _refreshTimer;
  String _filter = 'All';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _push = ChatPushService.instance.hints.listen((_) { if (mounted && ModalRoute.of(context)?.isCurrent == true) { _refreshTimer?.cancel(); _refreshTimer = Timer(const Duration(seconds: 2), _load); } });
  }

  @override
  void dispose() {
    _push?.cancel(); _refreshTimer?.cancel();
    _search.dispose();
    _service.client.close();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (_busy || (more && _cursor == null)) return;
    setState(() { _busy = true; _error = null; });
    try {
      final token = _token ?? await Authtokenuser.getToken();
      if (token == null || token.isEmpty) throw StateError('Sign in again');
      final user = _myId == null ? await AuthApi.getAuthUser(token) : null;
      final id = _myId ?? int.tryParse(user?['id']?.toString() ?? '');
      if (id == null) throw StateError('Could not verify session');
      final page = await _service.conversations(token, cursor: more ? _cursor : null);
      if (!mounted) return;
      setState(() {
        _token = token;
        _myId = id;
        if (!more) _rows.clear();
        final ids = _rows.map((r) => r.id).toSet();
        _rows.addAll(page.items.where((r) => ids.add(r.id)));
        _cursor = page.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load chats. Check your connection or sign in again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(Conversation row) async {
    if (_token == null || _myId == null) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ChangeNotifierProvider(
      create: (_) => ChatProvider(),
      child: EnquiryChatbox(conversationId: row.id, propertyId: row.propertyId,
        receiverId: row.counterpartId, myId: _myId!, userName: row.counterpartName,
        token: _token!, propertyTitle: row.propertyTitle, thumbnailUrl: row.thumbnailUrl),
    )));
    if (mounted) _load();
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Sign out?'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out'))],
    ));
    if (confirm != true || !mounted) return;
    try {
      final token = _token ?? await Authtokenuser.getToken();
      if (token != null) await AuthApi.logout(token);
      await ChatPushService.instance.logout();
      await Authtokenuser.removetoken();
      if (!mounted) return;
      context.read<AuthProvider>().clearSession();
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not sign out. Please retry.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _search.text.trim().toLowerCase();
    final visible = _rows.where((r) => (_filter != 'Unread' || r.unreadCount > 0) &&
      ('${r.counterpartName} ${r.propertyTitle} ${r.lastMessagePreview ?? ''}').toLowerCase().contains(q)).toList();
    final groups = context.watch<GroupProvider>().groups.where((g) => (g['name']?.toString() ?? '').toLowerCase().contains(q)).toList();
    final showGroups = _filter == 'All' || _filter == 'Groups';
    final showPrivate = _filter != 'Groups';
    return Scaffold(
      appBar: AppBar(title: Row(children: [Icon(Icons.home_work_outlined, color: scheme.primary, size: 28), const SizedBox(width: 8), Text('Spot365', style: TextStyle(fontWeight: FontWeight.w800, color: scheme.onSurface))]),
        actions: [
          IconButton(tooltip: 'Link web device', onPressed: _token == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => LinkWebDeviceScreen(token: _token!))), icon: const Icon(Icons.qr_code_scanner)),
          PopupMenuButton<String>(tooltip: 'Chat settings', onSelected: (value) {
            if (value == 'theme') context.read<ThemeProvider>().toggleTheme();
            if (value == 'logout') _logout();
          }, itemBuilder: (_) => const [PopupMenuItem(value: 'theme', child: Text('Change theme')), PopupMenuItem(value: 'logout', child: Text('Sign out'))]),
        ]),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Align(alignment: Alignment.centerLeft,
          child: Text('Messages', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.8)))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: TextField(controller: _search,
          onChanged: (_) => setState(() {}), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search conversations', filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Wrap(spacing:8, children: ['All','Groups','Private','Unread'].map((label)=>ChoiceChip(label:Text(label),selected:_filter==label,onSelected:(_)=>setState(()=>_filter=label))).toList())),
        Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 8), child: Card(elevation: 0, margin: EdgeInsets.zero, color: scheme.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)), child: ListTile(leading: CircleAvatar(backgroundColor: scheme.primaryContainer, child: Icon(Icons.campaign_outlined, color: scheme.onPrimaryContainer)),
          title: const Text('Nearby requirements', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Property announcements by city'),
          trailing: const Icon(Icons.chevron_right), onTap: _token == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnnouncementsScreen(token: _token!)))))),
        const Divider(height: 1),
        if (_error != null) ListTile(title: Text(_error!), trailing: TextButton(onPressed: _load, child: const Text('Retry'))),
        if (_busy) const LinearProgressIndicator(),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: ListView(children: [
          if ((!showPrivate || visible.isEmpty) && (!showGroups || groups.isEmpty) && !_busy && _error == null)
            const Padding(padding: EdgeInsets.all(24), child: Text('No conversations yet. Open a property from Groups to start a conversation.')),
          if(showGroups) for(final group in groups) Padding(padding:const EdgeInsets.symmetric(horizontal:10,vertical:3),child:ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:10,vertical:4),leading:CircleAvatar(radius:24,backgroundColor:scheme.primaryContainer,child:Icon(Icons.groups_outlined,color:scheme.onPrimaryContainer)),title:Text(group['name']?.toString()??'Group',style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Text('${group['members_count']??0} members'),trailing:const Icon(Icons.chevron_right),onTap:_token==null?null:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PropertyListScreen(group:group,token:_token!))))),
          if(showPrivate) for (final row in visible) Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            tileColor: row.unreadCount > 0 ? scheme.primaryContainer.withValues(alpha: .42) : scheme.surface,
            leading: CircleAvatar(radius: 24, backgroundColor: scheme.primaryContainer, child: Text(row.counterpartName.isEmpty ? '?' : row.counterpartName.substring(0, 1).toUpperCase(), style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700))),
            title: Text(row.counterpartName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${row.propertyTitle}\n${row.lastMessagePreview ?? 'Start a conversation'}', maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (row.lastMessageAt != null) Text(TimeOfDay.fromDateTime(row.lastMessageAt!.toLocal()).format(context), style: Theme.of(context).textTheme.labelSmall),
              if (row.unreadCount > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Badge(backgroundColor: scheme.primary, textColor: scheme.onPrimary, label: Text('${row.unreadCount}'))),
            ]), onTap: () => _open(row))),
          if (showPrivate && _cursor != null) TextButton(onPressed: _busy ? null : () => _load(more: true), child: const Text('Load more')),
        ]))),
      ]),
    );
  }
}
