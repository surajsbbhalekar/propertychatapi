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
import 'search_home_screen.dart';
import '../ui/spot_mobile.dart';
import '../services/api_urls.dart';
import 'enquiry_chatbox.dart';
import 'property_list_screen.dart';
import '../providers/group_provider.dart';

class ChatInboxScreen extends StatefulWidget {
  const ChatInboxScreen({super.key, this.groupsOnly = false, this.onCreateGroup});
  final bool groupsOnly;
  final VoidCallback? onCreateGroup;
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

  Future<void> _openGroup(dynamic group) async {
    if (_token == null) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyListScreen(group: group, token: _token!)));
    if (mounted) _refresh();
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

  DateTime? _groupDate(dynamic group) {
    final message = DateTime.tryParse(group['last_group_message_at']?.toString() ?? '');
    final property = DateTime.tryParse(group['last_property_at']?.toString() ?? '');
    if (message == null) return property;
    if (property == null) return message;
    return message.isAfter(property) ? message : property;
  }

  Future<void> _chooseInquiry(List<Conversation> rows) async {
    final selected = await showModalBottomSheet<Conversation>(
      context: context, showDragHandle: true, isScrollControlled: true,
      builder: (context) => SafeArea(child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .65),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 18), children: [
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('Property inquiries',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          for (final row in rows) ListTile(
            leading: const Icon(Icons.apartment_outlined),
            title: Text(row.propertyTitle.isEmpty ? 'Property inquiry' : row.propertyTitle),
            subtitle: Text(row.lastMessagePreview ?? 'Start a conversation', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: row.unreadCount > 0 ? Badge(label: Text('${row.unreadCount}')) : const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, row),
          ),
        ]),
      )),
    );
    if (selected != null && mounted) await _open(selected);
  }

  Widget _mobileInbox() {
    final scheme = Theme.of(context).colorScheme;
    final query = _search.text.trim().toLowerCase();
    final showGroups = _filter == 'All' || _filter == 'Groups';
    final showPrivate = _filter != 'Groups';
    final groups = context.watch<GroupProvider>().groups.where((group) =>
      (group['name']?.toString() ?? '').toLowerCase().contains(query)).toList();
    // Preserve every property conversation; contacts open a chooser when they have multiple inquiries.
    final contacts = <int, List<Conversation>>{};
    for (final row in _rows) {
      contacts.putIfAbsent(row.counterpartId, () => []).add(row);
    }
    final threads = <({DateTime? date, Widget child})>[];
    if (showGroups) {
      for (final group in groups) {
        final date = _groupDate(group);
        final name = group['name']?.toString() ?? 'Group';
        threads.add((date: date, child: SpotMobileThreadTile(
          key: ValueKey('mobile-group-${group['id']}'),
          avatar: _avatar(name, group: true, image: group['group_image']?.toString()),
          title: name, preview: _groupPreview(group),
          time: date == null ? null : spotThreadTime(context, date),
          requests: int.tryParse(group['pending_requests_count']?.toString() ?? '') ?? 0,
          onTap: _token == null ? null : () => _openGroup(group),
        )));
      }
    }
    if (showPrivate) {
      for (final contact in contacts.values) {
        final matching = contact.where((r) => ('${r.counterpartName} ${r.propertyTitle} ${r.lastMessagePreview ?? ''}').toLowerCase().contains(query)
          && (_filter != 'Unread' || r.unreadCount > 0)).toList();
        if (matching.isEmpty) continue;
        matching.sort((a, b) => (b.lastMessageAt?.millisecondsSinceEpoch ?? 0).compareTo(a.lastMessageAt?.millisecondsSinceEpoch ?? 0));
        final row = matching.first;
        final unread = contact.fold<int>(0, (sum, item) => sum + item.unreadCount);
        threads.add((date: row.lastMessageAt, child: SpotMobileThreadTile(
          key: ValueKey('mobile-contact-${row.counterpartId}'),
          avatar: _avatar(row.counterpartName), title: row.counterpartName,
          preview: row.lastMessagePreview ?? 'Start a conversation',
          contextLabel: '${row.propertyTitle.isEmpty ? 'Property inquiry' : row.propertyTitle}${contact.length > 1 ? ' · ${contact.length} properties' : ''}',
          time: row.lastMessageAt == null ? null : spotThreadTime(context, row.lastMessageAt!),
          unread: unread,
          onMore: contact.length > 1 ? () => _chooseInquiry(contact) : null,
          onTap: () => _open(row),
        )));
      }
    }
    threads.sort((a, b) => (b.date?.millisecondsSinceEpoch ?? 0).compareTo(a.date?.millisecondsSinceEpoch ?? 0));
    final loadingGroups = context.watch<GroupProvider>().isLoading;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false, elevation: 0, shape: const Border(),
        toolbarHeight: 62, titleSpacing: 18,
        title: Row(children: [
          if (!widget.groupsOnly) ...[
            Icon(Icons.home_work_outlined, color: scheme.primary, size: 28),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(widget.groupsOnly ? 'Groups' : 'Spot365',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: scheme.primary, letterSpacing: -.8),
            overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          IconButton(tooltip: 'Link web device', onPressed: _token == null ? null : () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => LinkWebDeviceScreen(token: _token!))),
            icon: const Icon(Icons.qr_code_scanner_rounded)),
          PopupMenuButton<String>(
            tooltip: 'More options',
            onSelected: (value) {
              if (value == 'refresh') _refresh();
              if (value == 'theme') context.read<ThemeProvider>().toggleTheme();
              if (value == 'logout') _logout();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'refresh', child: Text('Refresh')),
              PopupMenuItem(value: 'theme', child: Text('Change theme')),
              PopupMenuItem(value: 'logout', child: Text('Sign out')),
            ],
          ),
          const SizedBox(width: 5),
        ],
      ),
      floatingActionButton: widget.onCreateGroup == null || MediaQuery.viewInsetsOf(context).bottom > 0 ? null : FloatingActionButton.extended(
        heroTag: 'mobile-create-group', tooltip: 'Create group',
        backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 3,
        onPressed: widget.onCreateGroup, icon: const Icon(Icons.group_add_outlined), label: const Text('New group'),
      ),
      body: RefreshIndicator(onRefresh: _refresh, child: ListView(
        controller: _listScroll, physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 92),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: TextField(
            controller: _search, onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: widget.groupsOnly ? 'Search your groups' : 'Search chats or properties',
              prefixIcon: const Icon(Icons.search_rounded), filled: true,
              fillColor: scheme.surfaceContainerHighest,
              suffixIcon: query.isEmpty ? null : IconButton(tooltip: 'Clear search', onPressed: () {
                _search.clear();
                setState(() {});
              }, icon: const Icon(Icons.close, size: 19)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          )),
          if (!widget.groupsOnly) Padding(padding: const EdgeInsets.fromLTRB(16, 2, 12, 5), child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: ['All', 'Unread', 'Groups', 'Private'].map((label) => Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(label: Text(label, style: TextStyle(fontWeight: _filter == label ? FontWeight.w700 : FontWeight.w500)),
                selected: _filter == label, showCheckmark: false,
                onSelected: (_) => setState(() => _filter = label)),
            )).toList()),
          )),
          if (showGroups) Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 8), child: Material(
            color: scheme.primaryContainer, borderRadius: BorderRadius.circular(14),
            child: InkWell(borderRadius: BorderRadius.circular(14), onTap: _discover,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                child: Row(children: [
                  Icon(Icons.explore_outlined, color: scheme.onPrimaryContainer, size: 25),
                  const SizedBox(width: 11),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Discover groups', style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
                    Text('Find your property community', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                  ])),
                  Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
                ]),
              ),
            ),
          )),
          if (_busy || (showGroups && loadingGroups)) const LinearProgressIndicator(minHeight: 2),
          if (_error != null) ListTile(title: Text(_error!), trailing: TextButton(onPressed: _refresh, child: const Text('Retry'))),
          if (threads.isEmpty && !_busy && !loadingGroups && _error == null) Padding(
            padding: const EdgeInsets.fromLTRB(26, 42, 26, 22), child: Column(children: [
              CircleAvatar(radius: 29, backgroundColor: scheme.primaryContainer,
                child: Icon(widget.groupsOnly ? Icons.groups_outlined : Icons.chat_bubble_outline_rounded,
                  color: scheme.onPrimaryContainer, size: 28)),
              const SizedBox(height: 15),
              Text(query.isNotEmpty ? 'No matching conversations' : _filter == 'Unread' ? 'You’re all caught up' :
                widget.groupsOnly ? 'No joined groups yet' : 'No conversations yet',
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(query.isNotEmpty ? 'Try another search.' : _filter == 'Unread' ? 'New unread messages will appear here.' :
                'Explore groups and start a property conversation.', textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant)),
              if (query.isEmpty && _filter != 'Unread') TextButton(onPressed: _discover, child: const Text('Browse groups')),
            ]),
          ),
          for (final thread in threads) ...[
            thread.child,
            Divider(height: 1, indent: 75, endIndent: 16, color: scheme.outlineVariant.withValues(alpha: .6)),
          ],
          if (showPrivate && _cursor != null) TextButton(onPressed: _busy ? null : () => _load(more: true), child: const Text('Load more')),
        ],
      )),
    );
  }

  @override
  Widget build(BuildContext context) => _mobileInbox();
}
