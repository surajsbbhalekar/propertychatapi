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

  void _search(String value) {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    context.read<GroupSearcProvider>().searchGroups(value, token);
  }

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
        context.read<GroupSearcProvider>().refreshCurrent();
      }
    }
  }
  Future<void> _initData() async {
    final savedToken = await Authtokenuser.getToken();
    if (!mounted) return;
    setState(() => token = savedToken);
    // Reset the previous visit, but never fetch the unfiltered directory.
    _search(_searchController.text);
  }

  @override
  void initState() {
    super.initState();
    _initData();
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

  Widget _empty(IconData icon, String title, String description) {
    final theme = Theme.of(context);
    return Center(child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(22)),
          child: Icon(icon, size: 32, color: theme.colorScheme.onPrimaryContainer)),
        const SizedBox(height: 20),
        Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
        const SizedBox(height: 10),
        Text(description, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center),
      ]),
    ));
  }

  Future<void> _changePage(Future<void> Function() action) async {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    await action();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Discover groups')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 18), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Find your next community', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Search by group name or area.', style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 18),
            TextField(
              controller: _searchController, maxLength: 255,
              textInputAction: TextInputAction.search,
              onChanged: _search,
              decoration: InputDecoration(hintText: 'e.g. Nagpur properties', prefixIcon: const Icon(Icons.search),
                counterText: '', filled: true, fillColor: scheme.surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(vertical: 17, horizontal: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.outlineVariant)),
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (_, value, __) => value.text.isEmpty ? const SizedBox.shrink() :
                    IconButton(tooltip: 'Clear search', onPressed: () { _searchController.clear(); _search(''); }, icon: const Icon(Icons.close)),
                ),
              ),
            ),
          ])),
          Expanded(child: Consumer<GroupSearcProvider>(builder: (context, provider, _) {
            if (token == null) {
              return _empty(Icons.account_circle_outlined, 'Sign in to discover groups', 'Your session is needed to search public groups.');
            }
            if (!provider.canSearch) {
              return _empty(Icons.manage_search, 'Search public groups', 'Enter at least 2 characters to find a group.');
            }
            if (provider.isLoading && provider.groups.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (provider.groups.isEmpty && provider.error == null) {
              return _empty(Icons.search_off, 'No groups found', 'Try another group name or area.');
            }
            return Column(children: [
              if (provider.error != null) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: Card(
                color: scheme.errorContainer, child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                  Expanded(child: Text(provider.error!, style: TextStyle(color: scheme.onErrorContainer))),
                  TextButton(onPressed: provider.isLoading ? null : provider.retry, child: const Text('Retry')),
                ])),
              )),
              if (provider.groups.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: Row(children: [
                Text('${provider.groups.length} groups', style: theme.textTheme.labelLarge),
                const Spacer(), Text('Page ${provider.pageNumber}', style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
              ])),
              if (provider.isLoading) const LinearProgressIndicator(),
              Expanded(child: ListView.separated(
                key: ValueKey(provider.query), controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: provider.groups.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final group = provider.groups[index];
                  final image = group['group_image']?.toString();
                  final name = group['name']?.toString() ?? 'Unnamed group';
                  final membership = GroupMembership.fromGroup(group);
                  final joining = _joining.contains(group['id'].toString());
                  final disabled = provider.isLoading || joining || membership.isRestricted;
                  return Material(
                    color: scheme.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: scheme.outlineVariant)),
                    child: InkWell(borderRadius: BorderRadius.circular(16),
                      onTap: disabled ? null : () => _open(group, join: !membership.isMember),
                      child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                        CircleAvatar(radius: 24, backgroundColor: scheme.primaryContainer,
                          foregroundImage: _groupImage(image), child: Icon(Icons.groups_outlined, color: scheme.onPrimaryContainer)),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 5),
                          Text('${group['members_count'] ?? 0} members · ${membership.isOwner ? 'Your group' : membership.isMember ? 'Joined' : membership.isRestricted ? 'Unavailable' : 'Public group'}',
                            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                        ])),
                        const SizedBox(width: 8),
                        if (membership.isRestricted) const Icon(Icons.block_outlined)
                        else if (membership.isMember) TextButton(onPressed: disabled ? null : () => _open(group), child: const Text('Open'))
                        else FilledButton.tonal(onPressed: disabled ? null : () => _open(group, join: true), child: Text(joining ? 'Joining…' : 'Join')),
                      ])),
                    ),
                  );
                },
              )),
              if (provider.hasPrevious || provider.hasMoreData) Material(
                color: scheme.surface, child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 16), child: Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: provider.isLoading || !provider.hasPrevious ? null : () => _changePage(provider.previousPage),
                    icon: const Icon(Icons.chevron_left), label: const Text('Previous'))),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton.icon(
                    onPressed: provider.isLoading || !provider.hasMoreData ? null : () => _changePage(provider.loadMore),
                    icon: const Icon(Icons.chevron_right), label: const Text('Next'))),
                ])),
              ),
            ]);
          })),
        ]),
      ))),
    );
  }
}
