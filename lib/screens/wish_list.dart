import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/property_provider.dart';
import 'enquiry_chatbox.dart';
import '../ui/spot_theme.dart';

class WishlistScreen extends StatefulWidget {

  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  final ScrollController _scrollController = ScrollController();
String? token;
  @override
  void initState() {
    super.initState();
    // Screen load hote hi wishlist fetch karein
    _initData();
  }

  Future<void> _initData() async {
    final savedToken = await Authtokenuser.getToken();
    if (!mounted || savedToken == null) return;
    setState(() => token = savedToken);
    await context.read<PropertyProvider>().fetchMyWishlist(savedToken);
  }
  final _search = TextEditingController();

  @override
  void dispose() {
    _scrollController.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: SpotTheme.wall(context),
      appBar: AppBar(title: const Text('My wishlist')),
      body: SafeArea(child: Column(children: [
        Container(color: scheme.surface, padding: const EdgeInsets.all(14),
          child: TextField(controller: _search, onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Search saved properties', prefixIcon: Icon(Icons.search)))),
        Expanded(child: Consumer<PropertyProvider>(builder: (context, provider, _) {
          final query = _search.text.trim().toLowerCase();
          final items = provider.wishlistProperties.where((p) =>
            '${p['title'] ?? ''} ${p['address'] ?? ''} ${p['city'] ?? ''} ${p['locality'] ?? ''}'.toLowerCase().contains(query)).toList();
          if (provider.isLoading && items.isEmpty) return const Center(child: CircularProgressIndicator());
          if (items.isEmpty) return Center(child: Text(query.isEmpty ? 'No saved properties.' : 'No matching properties.', style: TextStyle(color: scheme.onSurfaceVariant)));
          return LayoutBuilder(builder: (context, bounds) {
            final columns = bounds.maxWidth >= 1000 ? 3 : bounds.maxWidth >= 650 ? 2 : 1;
            return RefreshIndicator(onRefresh: _initData, child: ListView.builder(
              controller: _scrollController, physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: (items.length / columns).ceil(),
              itemBuilder: (context, index) {
                final chunk = items.skip(index * columns).take(columns).toList();
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final p in chunk) Expanded(child: Padding(
                    padding: const EdgeInsets.all(6), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SpotPropertyCard(key: ValueKey(p['id']), property: _normalize(p)),
                      Align(alignment: Alignment.centerRight, child: TextButton.icon(
                        onPressed: token == null ? null : () => provider.removeFromWishlist(token!, p['id']),
                        icon: const Icon(Icons.favorite), label: const Text('Remove from wishlist'))),
                    ]),
                  )),
                  for (var i = chunk.length; i < columns; i++) const Expanded(child: SizedBox()),
                ]);
              },
            ));
          });
        })),
      ])),
    );
  }

  Map<String, dynamic> _normalize(dynamic property) {
    final data = Map<String, dynamic>.from(property as Map);
    if (data['property_images'] is String) {
      try { data['property_images'] = jsonDecode(data['property_images'] as String); }
      catch (_) { data['property_images'] = []; }
    }
    return data;
  }
}
