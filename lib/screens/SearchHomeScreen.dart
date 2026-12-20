import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/group_provider.dart';
import 'package:spot365/providers/group_search_provider.dart';
import 'package:spot365/screens/PropertyListScreen.dart'; // Apna provider path check karein

class SearchHomeScreen extends StatefulWidget {
  const SearchHomeScreen({super.key});

  @override
  State<SearchHomeScreen> createState() => _SearchHomeScreenState();
}

class _SearchHomeScreenState extends State<SearchHomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String? token;
  Future<void> _initData() async {
    String? savedToken = await Authtokenuser.getToken();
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- 1. SEARCH SECTION ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              child: Row(
                children: [
                  Expanded(
                    child: _buildGlassWidget(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          // Search logic with Debounce (Provider handle karega)
                          context.read<GroupSearcProvider>().searchGroups(value,token);
                        },
                        decoration: InputDecoration(
                          hintText: "Search property groups...",
                          prefixIcon: const Icon(Icons.search_rounded, color: Colors.green),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 25, vertical: 10),
              child: Text("Property Groups", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            ),

            // --- 2. GROUP LIST USING PROVIDER ---
            Expanded(
              child: Consumer<GroupSearcProvider>(
                builder: (context, provider, child) {
                  if (provider.isLoading) {
                    return const Center(child: CircularProgressIndicator(color: Colors.green));
                  }

                  if (provider.groups.isEmpty) {
                    return const Center(child: Text("Bhai, koi group nahi mila!"));
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: provider.groups.length + (provider.isLoadMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index < provider.groups.length) {
                        return _buildGroupTile(provider.groups[index],token);
                      } else {
                        return const Padding(
                          padding: EdgeInsets.all(10),
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- TELEGRAM STYLE GROUP TILE ---
  Widget _buildGroupTile(dynamic group,token) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _buildGlassWidget(
        child: ListTile(
          contentPadding: const EdgeInsets.all(10),
          leading: CircleAvatar(
            radius: 28,
            backgroundColor: Colors.green.withOpacity(0.1),
            backgroundImage: group['group_image'] != null
                ? NetworkImage(group['group_image'])
                : null,
            child: group['group_image'] == null
                ? const Icon(Icons.group, color: Colors.green)
                : null,
          ),
          title: Text(
            group['name'] ?? "Unnamed Group",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          subtitle: Text("${group['properties_count'] ?? 0} properties"),
          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
          onTap: () {
            // Navigate to group detail
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PropertyListScreen(
                  group: group, // Poora group object pass kar rahe hain (id, is_my_group, etc.)
                  token: token, // Jo token aapne _initData mein save kiya tha
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // --- REUSABLE GLASS WIDGET (Your Original Code) ---
  Widget _buildGlassWidget({required Widget child, double? width, double? height}) {
    return Container(
      width: width, height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.8), width: 1.5),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}