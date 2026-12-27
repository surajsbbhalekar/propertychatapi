import 'package:flutter/material.dart';
import '../services/api_urls.dart';
import '../model/group_membership.dart';
import '../providers/group_provider.dart';
import '../services/property_service.dart';
import 'package:provider/provider.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/group_search_provider.dart';
import 'package:spot365/screens/property_list_screen.dart'; // Apna provider path check karein

class SearchHomeScreen extends StatefulWidget {
  const SearchHomeScreen({super.key});

  @override
  State<SearchHomeScreen> createState() => _SearchHomeScreenState();
}

class _SearchHomeScreenState extends State<SearchHomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String? token;
  final Set<String> _joining = {};

  Future<void> _open(Map group, {bool join = false}) async {
    if (token == null) return;
    final id = group['id'].toString();
    if (_joining.contains(id)) return;
    try {
      if (join) {
        setState(() => _joining.add(id));
        final status = await PropertyService().joinGroup(token!, int.parse(id));
        if (!mounted) return;
        if (status != 'approved') {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Membership ${status ?? 'unavailable'}')));
          return;
        }
        group = {...group, 'membership_status': 'approved'};
        context.read<GroupProvider>().refreshGroups(token!);
      }
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyListScreen(group: group, token: token!)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) {
        setState(() => _joining.remove(id));
        context.read<GroupSearcProvider>().searchGroups(_searchController.text, token);
      }
    }
  }
  Future<void> _initData() async {
    String? savedToken = await Authtokenuser.getToken();
    if (!mounted) return;
    if (savedToken != null) {
      setState(() => token = savedToken);
      // Backend se details fetch karke controllers bharna

    }
   // Future.microtask(() =>
        context.read<GroupSearcProvider>().searchGroups("",token);
    //);
  }
  @override
  void initState() {
    super.initState();
    // Initial data load (Saare groups dikhane ke liye)
    _initData();



    // Infinite Scroll / Load More Logic
    _scrollController.addListener(() {
      if (_scrollController.position.pixels == _scrollController.position.maxScrollExtent) {
        context.read<GroupSearcProvider>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ImageProvider? _groupImage(String? image) {
    if (image == null || image.isEmpty) return null;
    try {
      final uri = Uri.parse(ApiUrls.domainbaseUrl).resolve(image);
      return ApiUrls.allowsMedia(uri) ? NetworkImage(uri.toString()) : null;
    } catch (_) { return null; }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Discover groups')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
            child: Text('Find and join property communities', style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant))),
          Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 16), child: TextField(
            controller: _searchController,
            onChanged: (value) => context.read<GroupSearcProvider>().searchGroups(value, token),
            decoration: const InputDecoration(hintText: 'Search any group', prefixIcon: Icon(Icons.search)),
          )),
          const Divider(height: 1),
          Expanded(child: Consumer<GroupSearcProvider>(builder: (context, provider, _) {
            if (provider.isLoading && provider.groups.isEmpty) return const Center(child: CircularProgressIndicator());
            if (provider.groups.isEmpty) return Center(child: Text('No matching groups.', style: TextStyle(color: scheme.onSurfaceVariant)));
            return ListView.separated(
              controller: _scrollController,
              itemCount: provider.groups.length + (provider.isLoadMore ? 1 : 0),
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index >= provider.groups.length) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                final group = provider.groups[index];
                final image = group['group_image']?.toString();
                final name = group['name']?.toString() ?? 'Unnamed group';
                final membership = GroupMembership.fromGroup(group as Map);
                final joining = _joining.contains(group['id'].toString());
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                  leading: CircleAvatar(radius: 25, backgroundColor: scheme.primaryContainer,
                    foregroundImage: _groupImage(image),
                    child: Icon(Icons.groups_outlined, color: scheme.onPrimaryContainer)),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${group['members_count'] ?? 0} members · ${membership.isOwner ? 'Your group' : membership.isMember ? 'Joined' : membership.isRestricted ? 'Unavailable' : 'Public group'}'),
                  trailing: membership.isRestricted ? const Icon(Icons.block_outlined) : membership.isMember
                    ? TextButton(onPressed: () => _open(group), child: const Text('Open'))
                    : FilledButton.tonal(onPressed: joining || token == null ? null : () => _open(group, join: true), child: Text(joining ? 'Joining…' : 'Join')),
                  onTap: token == null || membership.isRestricted ? null : () => _open(group, join: !membership.isMember),
                );
              },
            );
          })),
        ]),
      ))),
    );
  }
}
