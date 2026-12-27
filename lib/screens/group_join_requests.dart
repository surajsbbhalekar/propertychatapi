import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/api_urls.dart';

/// Owner-only pending-members screen using the same API as the web frontend.
class GroupJoinRequestsScreen extends StatefulWidget {
  const GroupJoinRequestsScreen({super.key, required this.groupId, required this.token});
  final int groupId;
  final String token;

  @override
  State<GroupJoinRequestsScreen> createState() => _GroupJoinRequestsScreenState();
}

class _GroupJoinRequestsScreenState extends State<GroupJoinRequestsScreen> {
  final _client = http.Client();
  final _members = <Map<String, dynamic>>[];
  bool _loading = false;
  int? _updating;
  int _page = 1, _lastPage = 1;
  String? _error;

  Map<String, String> get _headers => {
    'Authorization': 'Bearer ${widget.token}', 'Accept': 'application/json', 'Content-Type': 'application/json',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || _updating != null) return;
    final page = more ? _page + 1 : 1;
    setState(() { _loading = true; _error = null; });
    try {
      final response = await _client.get(Uri.parse('${ApiUrls.baseUrl}/groups/${widget.groupId}/members/pending').replace(queryParameters: {'page': '$page'}), headers: _headers).timeout(const Duration(seconds: 20));
      final raw = jsonDecode(response.body) as Map<String,dynamic>;
      if (response.statusCode >= 300 || raw['success'] != true) throw StateError('Could not load join requests');
      final data = raw['data'] as Map;
      final rows = (data['data'] as List).whereType<Map<String,dynamic>>().toList();
      if (!mounted) return;
      setState(() {
        if (!more) _members.clear();
        final existing = _members.map((r) => r['user_id']).toSet();
        _members.addAll(rows.where((r) => existing.add(r['user_id'])));
        _page = page;
        _lastPage = int.tryParse(data['last_page'].toString()) ?? page;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load join requests. Please retry.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _update(int userId, String status) async {
    if (_updating != null || _loading) return;
    setState(() => _updating = userId);
    try {
      final response = await _client.patch(Uri.parse('${ApiUrls.baseUrl}/groups/${widget.groupId}/members/$userId'),
        headers: _headers, body: jsonEncode({'status': status})).timeout(const Duration(seconds: 20));
      final raw = jsonDecode(response.body) as Map;
      if (response.statusCode >= 300 || raw['success'] != true) throw StateError('Membership update failed');
      if (!mounted) return;
      setState(() => _members.removeWhere((r) => r['user_id'].toString() == userId.toString()));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'approved' ? 'Member approved' : 'Request rejected')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update this request. Try again.')));
    } finally {
      if (mounted) setState(() => _updating = null);
    }
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(appBar: AppBar(title: const Text('Join requests'), actions: [
      IconButton(tooltip: 'Refresh', onPressed: _loading || _updating != null ? null : () => _load(), icon: const Icon(Icons.refresh)),
    ]), body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: Column(children: [
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      if (_error != null) ListTile(title: Text(_error!), trailing: TextButton(onPressed: () => _load(), child: const Text('Retry'))),
      Expanded(child: RefreshIndicator(onRefresh: _load, child: ListView(
        physics: const AlwaysScrollableScrollPhysics(), children: [
          if (!_loading && _error == null && _members.isEmpty) const Padding(padding: EdgeInsets.all(30),
            child: Center(child: Text('No pending requests.'))),
          for (final member in _members) ...[
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(backgroundColor: scheme.primaryContainer, child: Icon(Icons.person_outline, color: scheme.onPrimaryContainer)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(member['user']?['name']?.toString() ?? 'Group member', style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: Wrap(spacing: 8, children: [
                  OutlinedButton(onPressed: _updating != null || _loading ? null : () => _update(int.parse(member['user_id'].toString()), 'rejected'), child: const Text('Reject')),
                  FilledButton(onPressed: _updating != null || _loading ? null : () => _update(int.parse(member['user_id'].toString()), 'approved'), child: const Text('Approve')),
                ])),
              ],
            )),
            const Divider(height: 1),
          ],
          if (_page < _lastPage) TextButton(onPressed: _loading || _updating != null ? null : () => _load(more: true), child: const Text('Load more')),
        ],
      ))),
    ]))));
  }
}
