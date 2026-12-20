import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/api_urls.dart';

class AnnouncementsScreen extends StatefulWidget {
  final String token;
  const AnnouncementsScreen({super.key, required this.token});
  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  final _client = http.Client();
  final _cityQuery = TextEditingController();
  List<Map<String, dynamic>> _cities = [], _items = [];
  Map<String, dynamic>? _city;
  String? _cursor, _error;
  bool _busy = false;

  Future<Map<String, dynamic>> _request(String method, String path, {Map<String, String>? query, Map<String, dynamic>? data}) async {
    final request = http.Request(method, Uri.parse('${ApiUrls.baseUrl}/$path').replace(queryParameters: query));
    request.headers.addAll({'Authorization': 'Bearer ${widget.token}', 'Accept': 'application/json', 'Content-Type': 'application/json'});
    if (data != null) request.body = jsonEncode(data);
    final response = await http.Response.fromStream(await _client.send(request)).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) throw StateError('Request failed');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  List<Map<String, dynamic>> _list(dynamic data) => (data as List).whereType<Map<String, dynamic>>().toList();

  Future<void> _searchCities() async {
    if (_busy || _cityQuery.text.trim().length < 2) return;
    setState(() { _busy = true; _error = null; });
    try {
      final response = await _request('GET', 'announcement-cities', query: {'q': _cityQuery.text.trim()});
      if (mounted) setState(() => _cities = _list(response['data']));
    } catch (_) {
      if (mounted) setState(() => _error = 'City search failed. Please retry.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load({bool more = false}) async {
    if (_busy || _city == null || (more && _cursor == null)) return;
    final id = _city!['id'].toString();
    setState(() { _busy = true; _error = null; });
    try {
      final result = await _request('GET', 'announcements', query: {'city_id': id, if (more) 'cursor': _cursor!});
      if (mounted) {
        setState(() {
          final incoming = _list(result['data']);
          _items = more ? [..._items, ...incoming] : incoming;
          _cursor = result['next_cursor']?.toString();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load announcements. Please retry.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _post() async {
    if (_city == null || _busy) return;
    final title = TextEditingController(), area = TextEditingController(), description = TextEditingController(), budget = TextEditingController();
    String purpose = 'buy';
    final key = GlobalKey<FormState>();
    Map<String, dynamic>? body;
    try {
      body = await showDialog<Map<String, dynamic>>(context: context, builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Requirement in ${_city!['name']}'),
          content: SingleChildScrollView(child: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(initialValue: purpose, items: const [DropdownMenuItem(value: 'buy', child: Text('Buy')), DropdownMenuItem(value: 'rent', child: Text('Rent'))],
              onChanged: (v) => setDialogState(() => purpose = v ?? 'buy')),
            TextFormField(controller: title, maxLength: 140, decoration: const InputDecoration(labelText: 'Property requirement'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
            TextFormField(controller: area, maxLength: 120, decoration: const InputDecoration(labelText: 'Preferred area (optional)')),
            TextFormField(controller: budget, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Maximum budget (₹, optional)'), validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final n = double.tryParse(v);
              return n == null || !n.isFinite || n < 0 || n > 999999999999.99 ? 'Enter a valid budget' : null;
            }),
            TextFormField(controller: description, maxLength: 1000, maxLines: 3, decoration: const InputDecoration(labelText: 'Details (optional)')),
            const Text('Visible to users browsing this city for 30 days. Do not include private contact details.'),
          ]))),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(context, {'city_id': _city!['id'], 'purpose': purpose,
                  'title': title.text.trim(), 'area': area.text.trim(), 'description': description.text.trim(),
                  if (budget.text.trim().isNotEmpty) 'budget_max': budget.text.trim()});
              }
            }, child: const Text('Post'))],
        ),
      ));
    } finally {
      title.dispose(); area.dispose(); description.dispose(); budget.dispose();
    }
    if (body == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _request('POST', 'announcements', data: body);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not post requirement.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) _load();
  }

  Future<void> _close(int id) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _request('PATCH', 'announcements/$id/close');
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not close requirement.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) _load();
  }

  @override
  void dispose() {
    _client.close();
    _cityQuery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Announcements'), actions: [
      IconButton(tooltip: 'Post requirement', onPressed: _city == null || _busy ? null : _post, icon: const Icon(Icons.add)),
    ]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        Expanded(child: TextField(controller: _cityQuery, onSubmitted: (_) => _searchCities(),
          decoration: const InputDecoration(labelText: 'Search city', border: OutlineInputBorder()))),
        IconButton(onPressed: _busy ? null : _searchCities, icon: const Icon(Icons.search), tooltip: 'Search city'),
      ])),
      if (_cities.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: DropdownButtonFormField<int>(
        key: ValueKey(_cities.map((c) => c['id']).join(',')),
        key: ValueKey(_cities.any((c) => c['id'] == _city?['id']) ? _city?['id'] : null),
        initialValue: _cities.any((c) => c['id'] == _city?['id']) ? (_city?['id'] as int?) : null,
        decoration: const InputDecoration(labelText: 'Select city'),
        isExpanded: true,
        items: _cities.map((c) => DropdownMenuItem<int>(value: c['id'] as int, child: Text('${c['name']}, ${c['district'] ?? ''}', overflow: TextOverflow.ellipsis))).toList(),
        onChanged: _busy ? null : (id) {
          if (id == null) return;
          setState(() { _city = _cities.firstWhere((c) => c['id'] == id); _items = []; _cursor = null; });
          _load();
        },
      )),
      if (_city != null) ListTile(title: Text('Requirements in ${_city!['name']}'), trailing: IconButton(tooltip: 'Refresh', onPressed: _busy ? null : _load, icon: const Icon(Icons.refresh))),
      if (_busy) const LinearProgressIndicator(),
      if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
      Expanded(child: ListView(padding: const EdgeInsets.all(12), children: [
        if (_items.isEmpty && !_busy && _error == null) Text(_city == null ? 'Search and select a city to see requirements.' : 'No open requirements for this city.'),
        for (final item in _items) Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text((item['purpose'] ?? '').toString().toUpperCase(), style: TextStyle(color: Theme.of(context).colorScheme.primary)),
          Text(item['title'].toString(), style: Theme.of(context).textTheme.titleMedium),
          Text([item['area'], item['city']?['name']].where((v) => v != null && v.toString().isNotEmpty).join(', ')),
          if (item['budget_max'] != null) Text('Budget: ₹${item['budget_max']}'),
          if ((item['description'] ?? '').toString().isNotEmpty) Text(item['description'].toString()),
          Text('Posted by ${item['author']?['name'] ?? 'User'}'),
          if (item['is_mine'] == true) TextButton(onPressed: _busy ? null : () => _close(item['id'] as int), child: const Text('Close requirement')),
        ]))),
        if (_cursor != null) TextButton(onPressed: _busy ? null : () => _load(more: true), child: const Text('Load more')),
      ])),
    ]),
  );
}
