import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spot365/elements/property_widget_element.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/group_provider.dart';
import 'package:spot365/screens/PropertyListScreen.dart';
import 'package:spot365/components/ad_banner.dart';


class HomeTabContent extends StatefulWidget {
  const HomeTabContent({super.key});

  @override
  State<HomeTabContent> createState() => _HomeTabContentState();
}

class _HomeTabContentState extends State<HomeTabContent> {
  String token = "";
  final TextEditingController _searchcontroller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _initData();
    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() async {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.9) {
      final provider = Provider.of<GroupProvider>(context, listen: false);
      if (!provider.isLoading && token.isNotEmpty) {
        await provider.loadMoreGroups(token);
      }
    }
  }

  Future<void> _initData() async {
    String? savedToken = await Authtokenuser.getToken();
    if (savedToken != null) {
      setState(() => token = savedToken);
      Future.microtask(() =>
          Provider.of<GroupProvider>(context, listen: false).initGroups(token)
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          _buildTopBar(),
          _buildSearchBar(),
          if (token.isNotEmpty) AppAdBanner(placement: 'home_banner', token: token),
          const SizedBox(height: 20),
          Expanded(
            child: Consumer<GroupProvider>(
              builder: (context, provider, child) {
                if (provider.isLoading && provider.groups.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: provider.groups.length,
                  itemBuilder: (context, index) {
                    final group = provider.groups[index];
                    final bool isOwner = group['is_my_group'] == 1;

                    return PropertyWidgetElement.buildPropertyCard(
                      context: context,
                      title: group['name'],
                      members: "${group['members_count']} members",
                      isGradient: isOwner,
                      isOwner: isOwner,
                      badge: group['members_count'].toString(),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PropertyListScreen(
                              group: group,
                              token: token,
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- UI Components ---
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("Property Chats", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const CircleAvatar(radius: 18, backgroundImage: AssetImage('avatar.png')),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: TextField(
        controller: _searchcontroller,
        decoration: InputDecoration(
          hintText: "Search",
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchcontroller.dispose();
    super.dispose();
  }
}
