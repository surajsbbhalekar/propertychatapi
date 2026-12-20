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
  bool _unreadOnly = false;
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
    final visible = _rows.where((r) => (!_unreadOnly || r.unreadCount > 0) &&
      ('${r.counterpartName} ${r.propertyTitle} ${r.lastMessagePreview ?? ''}').toLowerCase().contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Spot365', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(tooltip: 'Theme', onPressed: () => context.read<ThemeProvider>().toggleTheme(), icon: const Icon(Icons.brightness_6_outlined)),
          IconButton(tooltip: 'Nearby announcements', onPressed: _token == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnnouncementsScreen(token: _token!))), icon: const Icon(Icons.notifications_none)),
          IconButton(tooltip: 'Link web device', onPressed: _token == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => LinkWebDeviceScreen(token: _token!))), icon: const Icon(Icons.qr_code_scanner)),
          IconButton(tooltip: 'Sign out', onPressed: _logout, icon: const Icon(Icons.logout)),
        ]),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Align(alignment: Alignment.centerLeft,
          child: Text('Chats', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: TextField(controller: _search,
          onChanged: (_) => setState(() {}), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search conversations', filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
          ChoiceChip(label: const Text('All'), selected: !_unreadOnly, onSelected: (_) => setState(() => _unreadOnly = false)),
          const SizedBox(width: 8),
          ChoiceChip(label: const Text('Unread'), selected: _unreadOnly, onSelected: (_) => setState(() => _unreadOnly = true)),
        ])),
        ListTile(leading: CircleAvatar(backgroundColor: scheme.primaryContainer, child: Icon(Icons.campaign_outlined, color: scheme.onPrimaryContainer)),
          title: const Text('Nearby requirements'), subtitle: const Text('Property announcements by city'),
          trailing: const Icon(Icons.chevron_right), onTap: _token == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnnouncementsScreen(token: _token!)))),
        const Divider(height: 1),
        if (_error != null) ListTile(title: Text(_error!), trailing: TextButton(onPressed: _load, child: const Text('Retry'))),
        if (_busy) const LinearProgressIndicator(),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: ListView(children: [
          if (visible.isEmpty && !_busy && _error == null)
            const Padding(padding: EdgeInsets.all(24), child: Text('No conversations yet. Open a property from Groups to start a conversation.')),
          for (final row in visible) ListTile(
            leading: CircleAvatar(backgroundColor: scheme.primaryContainer, child: Text(row.counterpartName.isEmpty ? '?' : row.counterpartName.substring(0, 1).toUpperCase())),
            title: Text(row.counterpartName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${row.propertyTitle}\n${row.lastMessagePreview ?? 'Start a conversation'}', maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: row.unreadCount > 0 ? Badge(label: Text('${row.unreadCount}')) : null, onTap: () => _open(row)),
          if (_cursor != null) TextButton(onPressed: _busy ? null : () => _load(more: true), child: const Text('Load more')),
        ]))),
      ]),
    );
  }
}
