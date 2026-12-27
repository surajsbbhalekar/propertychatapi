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
import 'search_home_screen.dart';
import '../ui/spot_theme.dart';
import '../services/api_urls.dart';
import 'enquiry_chatbox.dart';
import 'property_list_screen.dart';
import '../providers/group_provider.dart';

class ChatInboxScreen extends StatefulWidget {
  const ChatInboxScreen({super.key, this.groupsOnly = false, this.onCreateGroup, this.onAnnouncements});
  final bool groupsOnly;
  final VoidCallback? onCreateGroup, onAnnouncements;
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
  Conversation? _selectedConversation;
  dynamic _selectedGroup;
  final _listScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.groupsOnly) _filter = 'Groups';
    _load();
    _listScroll.addListener(_loadMoreGroups);
    _push = ChatPushService.instance.hints.listen((_) { if (mounted && ModalRoute.of(context)?.isCurrent == true) { _refreshTimer?.cancel(); _refreshTimer = Timer(const Duration(seconds: 2), _load); } });
  }

  @override
  void dispose() {
    _push?.cancel(); _refreshTimer?.cancel();
    _search.dispose();
    _listScroll.dispose();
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

  Future<void> _loadMoreGroups() async {
    if (_token == null || !_listScroll.hasClients || _filter == 'Private' || _filter == 'Unread') return;
    if (_listScroll.position.extentAfter < 240) {
      final groups = context.read<GroupProvider>();
      if (!groups.isLoading) await groups.loadMoreGroups(_token!);
    }
  }

  Future<void> _refresh() async {
    final token = _token ?? await Authtokenuser.getToken();
    if (mounted && token != null) {
      final groups = context.read<GroupProvider>();
      if (!groups.isLoading) await groups.initGroups(token);
    }
    if (!mounted) return;
    await _load();
  }

  Future<void> _discover() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchHomeScreen()));
    if (mounted) await _refresh();
  }

  void _closeDetail() {
    setState(() { _selectedGroup = null; _selectedConversation = null; });
    _refresh();
  }

  Widget _privateDetail(Conversation row, {bool embedded = false}) {
    return ChangeNotifierProvider(
      key: ValueKey('conversation-${row.id}'),
      create: (_) => ChatProvider(),
      child: EnquiryChatbox(conversationId: row.id, propertyId: row.propertyId,
        receiverId: row.counterpartId, myId: _myId!, userName: row.counterpartName,
        token: _token!, propertyTitle: row.propertyTitle, thumbnailUrl: row.thumbnailUrl,
        embedded: embedded, onClose: _closeDetail),
    );
  }

  Future<void> _open(Conversation row, bool wide) async {
    if (_token == null || _myId == null) return;
    if (wide) {
      setState(() { _selectedConversation = row; _selectedGroup = null; });
    } else {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => _privateDetail(row)));
      if (mounted) _load();
    }
  }

  Future<void> _openGroup(dynamic group, bool wide) async {
    if (_token == null) return;
    if (wide) {
      setState(() { _selectedGroup = group; _selectedConversation = null; });
    } else {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyListScreen(group: group, token: _token!)));
      if (mounted) _refresh();
    }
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

  String _groupPreview(dynamic group) {
    final messageTime = DateTime.tryParse(group['last_group_message_at']?.toString() ?? '');
    final propertyTime = DateTime.tryParse(group['last_property_at']?.toString() ?? '');
    final messageLatest = messageTime != null && (propertyTime == null || !messageTime.isBefore(propertyTime));
    final preview = (messageLatest ? group['last_group_message'] : group['last_property_title'])?.toString();
    return preview == null || preview.isEmpty ? '${group['members_count'] ?? 0} members' : preview;
  }

  ImageProvider? _groupImage(String? image) {
    if (image == null || image.isEmpty) return null;
    try {
      final uri = Uri.parse(ApiUrls.domainbaseUrl).resolve(image);
      return ApiUrls.allowsMedia(uri) ? NetworkImage(uri.toString()) : null;
    } catch (_) { return null; }
  }

  Widget _avatar(String name, {bool group = false, String? image}) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 23, backgroundColor: scheme.primaryContainer,
      foregroundImage: _groupImage(image),
      child: group ? Icon(Icons.groups_outlined, color: scheme.onPrimaryContainer) :
        Text(name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
          style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
    );
  }

  Widget _thread({required Widget leading, required String title, required String subtitle,
    Widget? trailing, String? contextLine, bool active = false, required VoidCallback? onTap}) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: active ? scheme.primaryContainer : scheme.surface,
      child: InkWell(onTap: onTap, child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(children: [
          leading, const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
            if (contextLine != null && contextLine.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(children: [Icon(Icons.apartment_outlined, size: 13, color: scheme.primary), const SizedBox(width: 4),
                Expanded(child: Text(contextLine, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)))])
            ],
          ])),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ]),
      )),
    );
  }

  Widget _inbox(bool wide) {
    final scheme = Theme.of(context).colorScheme;
    final q = _search.text.trim().toLowerCase();
    final visible = _rows.where((r) => (_filter != 'Unread' || r.unreadCount > 0) &&
      ('${r.counterpartName} ${r.propertyTitle} ${r.lastMessagePreview ?? ''}').toLowerCase().contains(q)).toList();
    final groups = context.watch<GroupProvider>().groups.where((g) => (g['name']?.toString() ?? '').toLowerCase().contains(q)).toList();
    final contacts = <int, List<Conversation>>{};
    for (final row in visible) {
      contacts.putIfAbsent(row.counterpartId, () => []).add(row);
    }
    final showGroups = _filter == 'All' || _filter == 'Groups';
    final showPrivate = _filter != 'Groups';
    return ColoredBox(color: scheme.surface, child: SafeArea(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 8, 4), child: Row(children: [
        Expanded(child: Text(_filter == 'Groups' ? 'Groups' : 'Messages',
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, letterSpacing: -.7))),
        IconButton(tooltip: 'Refresh conversations', onPressed: _refresh, icon: const Icon(Icons.refresh)),
        IconButton(tooltip: 'Create group', onPressed: widget.onCreateGroup, icon: const Icon(Icons.edit_square)),
        PopupMenuButton<String>(tooltip: 'Settings', onSelected: (value) {
          if (value == 'theme') context.read<ThemeProvider>().toggleTheme();
          if (value == 'logout') _logout();
          if (value == 'link' && _token != null) Navigator.push(context, MaterialPageRoute(builder: (_) => LinkWebDeviceScreen(token: _token!)));
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'link', child: Text('Link web device')),
          PopupMenuItem(value: 'theme', child: Text('Change theme')),
          PopupMenuItem(value: 'logout', child: Text('Sign out')),
        ]),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 7), child: TextField(controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(prefixIcon: const Icon(Icons.search, size: 20),
          hintText: _filter == 'Groups' ? 'Search any group' : 'Search chats or groups', isDense: true))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: Wrap(spacing: 5, runSpacing: 2,
        children: ['All', 'Groups', 'Private', 'Unread'].map((label) => ChoiceChip(
          label: Text(label, style: const TextStyle(fontSize: 12)), selected: _filter == label,
          onSelected: (_) => setState(() => _filter = label))).toList())),
      if (showGroups) Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), child: Material(
        color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12),
        child: InkWell(borderRadius: BorderRadius.circular(12), onTap: _discover,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13), child: Row(children: [
            Icon(Icons.search, color: scheme.onPrimaryContainer, size: 23), const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Discover groups', style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer)),
              Text('Find and join property communities', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ])), Icon(Icons.chevron_right, color: scheme.onPrimaryContainer, size: 18),
          ]))),
      )),
      const Divider(height: 1),
      if (_error != null) ListTile(title: Text(_error!), trailing: TextButton(onPressed: _refresh, child: const Text('Retry'))),
      if (_busy) const LinearProgressIndicator(minHeight: 2),
      Expanded(child: RefreshIndicator(onRefresh: _refresh, child: ListView(controller: _listScroll,
        physics: const AlwaysScrollableScrollPhysics(), children: [
          if (_filter == 'All') _thread(
            leading: CircleAvatar(radius: 23, backgroundColor: scheme.primaryContainer, child: Icon(Icons.campaign_outlined, color: scheme.onPrimaryContainer)),
            title: 'Announcements', subtitle: 'Property requirements by city',
            trailing: const Icon(Icons.chevron_right, size: 17),
            onTap: widget.onAnnouncements ?? (_token == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnnouncementsScreen(token: _token!))))),
          if ((!showPrivate || visible.isEmpty) && (!showGroups || groups.isEmpty) && !_busy && _error == null)
            Padding(padding: const EdgeInsets.all(24), child: Text(q.isNotEmpty ? 'No matching chats or groups.' :
              _filter == 'Private' ? 'Open a property in a group to start a private chat.' : 'No groups or conversations yet.',
              style: TextStyle(color: scheme.onSurfaceVariant))),
          if (showGroups) for (final group in groups) _thread(
            leading: _avatar(group['name']?.toString() ?? 'Group', group: true, image: group['group_image']?.toString()),
            title: group['name']?.toString() ?? 'Group',
            subtitle: _groupPreview(group),
            active: _selectedGroup != null && _selectedGroup['id'] == group['id'],
            trailing: (int.tryParse(group['pending_requests_count']?.toString() ?? '') ?? 0) > 0
                ? Badge(backgroundColor: scheme.primary, textColor: scheme.onPrimary, label: Text('${group['pending_requests_count']} requests'))
                : Text('${group['members_count'] ?? 0}', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
            onTap: _token == null ? null : () => _openGroup(group, wide)),
          if (showPrivate) for (final rows in contacts.values) _contact(rows, wide),
          if (showPrivate && _cursor != null) TextButton(onPressed: _busy ? null : () => _load(more: true), child: const Text('Load more')),
        ]))),
    ])));
  }

  Widget _contact(List<Conversation> rows, bool wide) {
    final scheme = Theme.of(context).colorScheme;
    final row = rows.first;
    final unread = rows.fold<int>(0, (count, item) => count + item.unreadCount);
    return _thread(
      leading: _avatar(row.counterpartName),
      title: row.counterpartName,
      subtitle: row.lastMessagePreview ?? 'Start a conversation',
      contextLine: '${row.propertyTitle}${rows.length > 1 ? ' · ${rows.length} properties' : ''}',
      active: _selectedConversation?.counterpartId == row.counterpartId,
      trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (row.lastMessageAt != null) Text(TimeOfDay.fromDateTime(row.lastMessageAt!.toLocal()).format(context),
          style: Theme.of(context).textTheme.labelSmall),
        if (unread > 0) Badge(backgroundColor: scheme.primary, textColor: scheme.onPrimary, label: Text('$unread')),
        if (rows.length > 1) PopupMenuButton<Conversation>(
          tooltip: 'Open another property inquiry', padding: EdgeInsets.zero,
          icon: const Icon(Icons.expand_more, size: 18),
          onSelected: (item) => _open(item, wide),
          itemBuilder: (_) => rows.map((item) => PopupMenuItem(value: item,
            child: Text(item.propertyTitle.isEmpty ? 'Property inquiry' : item.propertyTitle))).toList()),
      ]),
      onTap: () => _open(row, wide),
    );
  }

  Widget _detail() {
    if (_selectedGroup != null && _token != null) {
      return PropertyListScreen(key: ValueKey('group-${_selectedGroup['id']}'),
        group: _selectedGroup, token: _token!, embedded: true, onClose: _closeDetail);
    }
    if (_selectedConversation != null && _token != null && _myId != null) {
      return _privateDetail(_selectedConversation!, embedded: true);
    }
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(color: SpotTheme.wall(context), child: Center(child: Padding(
      padding: const EdgeInsets.all(32), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 410),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(radius: 45, backgroundColor: scheme.primaryContainer,
            child: Icon(Icons.chat_bubble_outline, color: scheme.primary, size: 42)),
          const SizedBox(height: 24),
          const Text('Find your property community', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.5)),
          const SizedBox(height: 10),
          Text('Browse groups to explore listings or open a private inquiry.', textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15, height: 1.5)),
          const SizedBox(height: 22),
          FilledButton(onPressed: _discover, child: const Text('Browse groups')),
          TextButton(onPressed: widget.onCreateGroup, child: const Text('Create a group')),
        ]),
      ),
    )));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, bounds) {
      final wide = bounds.maxWidth >= 764;
      if (!wide) return _inbox(false);
      return Row(children: [
        SizedBox(width: bounds.maxWidth >= 1100 ? 354 : 320, child: _inbox(true)),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(child: _detail()),
      ]);
    });
  }
}
