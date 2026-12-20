import 'dart:io';
import 'dart:async';
import '../services/chat_service.dart';
import '../services/chat_push_service.dart';
import 'package:spot365/screens/ChatInboxScreen.dart';
import 'package:spot365/screens/AnnouncementsScreen.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:spot365/elements/property_widget_element.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/group_provider.dart';
import 'package:spot365/screens/FilterScreen.dart';
import 'package:spot365/screens/ProfileScreen.dart';
import 'package:spot365/screens/PropertyListScreen.dart';
import 'package:spot365/screens/SearchHomeScreen.dart';
import 'package:spot365/screens/wish_list.dart';



class MainHomeTabs extends StatefulWidget {
  const MainHomeTabs({super.key});

  @override
  State<MainHomeTabs> createState() => _PropertyChatScreenState();
}

class _PropertyChatScreenState extends State<MainHomeTabs> with WidgetsBindingObserver {
  final _heartbeatApi = ChatService();
  Timer? _heartbeatTimer;
  bool _foreground = true, _beating = false;
  int _selectedIndex = 0;
  String token ="";
  final TextEditingController _groupNameController = TextEditingController();
  final TextEditingController _searchcontroller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  XFile? _selectedGroupImage;
  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initData();
    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() async{
    if (_scrollController.hasClients && _scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.9) {
      final provider = Provider.of<GroupProvider>(context, listen: false);
      if (!provider.isLoading) {
      await  provider.loadMoreGroups(token);
      }
    }
  }

  Future<void> _initData() async {
    // 1. Token read karein
    String? savedToken = await Authtokenuser.getToken();

    if (savedToken != null && mounted) {
      setState(() {
        token = savedToken;
      });

      _beat();
      ChatPushService.instance.bind(savedToken);
      // 2. Provider ke through groups fetch karein
      // listen: false zaroori hai kyunki hum build method ke bahar hain
      if (mounted) Provider.of<GroupProvider>(context, listen: false).initGroups(token);
    } else {
      // Agar token nahi milta toh login par bhej sakte hain
      print("Token not found");
    }}
  Future<void> _beat() async {
    _heartbeatTimer?.cancel();
    if (!mounted || !_foreground || token.isEmpty || _beating) return;
    _beating = true; var delay = 30;
    try { await _heartbeatApi.heartbeat(token); } catch (_) { delay = 60; }
    finally { _beating = false; if (mounted && _foreground) _heartbeatTimer = Timer(Duration(seconds: delay), _beat); }
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) { _beat(); } else { _heartbeatTimer?.cancel(); }
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _heartbeatTimer?.cancel();
    _heartbeatApi.client.close();
    _scrollController.dispose();
    _groupNameController.dispose();
    _searchcontroller.dispose();
    super.dispose();
  }
  Widget HomeWidget(){
    return SafeArea(
      child: Column(
        children: [
          // --- TOP BAR (Title + Account + Notification) ---
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween, // Isse Text left mein aur Icons right mein jayenge
              children: [
                // --- LEFT SIDE: Brand Name ---
                const Text(
                  "Groups",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF168B61),
                    letterSpacing: 1.2,
                  ),
                ),

                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: 'Find groups', icon: const Icon(Icons.search), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SearchHomeScreen()))),
                  IconButton(tooltip: 'Wishlist', icon: const Icon(Icons.favorite_border), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WishlistScreen()))),
                  IconButton(tooltip: 'Announcements', icon: const Icon(Icons.notifications_none), onPressed: token.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnnouncementsScreen(token: token)))),
                ]),
              ],
            ),
          ),

          // --- SEARCH BAR (Full Width) ---
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchcontroller,
              onChanged: (value) {
                // Search logic trigger karein
                Provider.of<GroupProvider>(context, listen: false).onSearchChanged(value, token);
              },
              decoration: InputDecoration(
                hintText: "Search",
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // --- PROPERTY GROUPS LIST ---
          Expanded(
              child:
              Consumer<GroupProvider>(
                builder: (context, provider, child) {
                  // Agar data load ho raha hai aur list khali hai
                  if (provider.isLoading && provider.groups.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return
                    ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: provider.groups.length,
                      itemBuilder: (context, index) {
                        final group = provider.groups[index];
                        final bool isOwner = group['is_my_group'] == 1;

                        // Static function call
                        return PropertyWidgetElement.buildPropertyCard(
                          context: context,
                          title: group['name'],
                          members: "${group['members_count']} members",
                          isGradient: isOwner,
                          isOwner: isOwner,
                          badge: group['members_count'].toString(),
                          onTap: () {
                            print("Tapped on ${group}");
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
                        );
                      },
                    );
                },
              )
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: _selectedIndex == 0 ? const ChatInboxScreen() : _selectedIndex == 1 ? HomeWidget() : const ProfileScreen(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: _selectedIndex == 1 && token.isNotEmpty ? FloatingActionButton(
          onPressed: () {
           // _showCreateGroupDialog(context);
            _showCreateDialog(context,token);
          },
          backgroundColor: const Color(0xFF126C4B), // Purple Color
          elevation: 6,
          shape: const CircleBorder(), // Isse perfect circle banega
          child: const Icon(Icons.add, color: Colors.white, size: 28),
        ) : null,

      // --- BOTTOM NAVIGATION BAR ---
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Colors.grey,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: 'Chats'),
          BottomNavigationBarItem(icon: Icon(Icons.groups_outlined), label: 'Groups'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }

  void _showCreateGroupDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Create New Group"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(
                hintText: "Group Name",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 15),
            // Aap yahan dropdown ya chips daal sakte hain (Residential/Commercial)
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              // Yahan aapka API call jayega jo humne pehle discuss kiya tha
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF126C4B)),
            child: const Text("Create", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  Widget _buildPropertyCard({
    required String title,
    required String members,
    required bool isGradient,
    required String imagePath,
    String? badge,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: isGradient
            ? const LinearGradient(
          colors: [Color(0xFF168B61), Color(0xFF126C4B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
            : null,
        color: isGradient ? null : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          // Image with Purple Border
          Container(
            padding: const EdgeInsets.all(2), // Border thickness
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isGradient ? Colors.white.withOpacity(0.5) : Colors.green.shade200,
                width: 2,
              ),
            ),
            child: CircleAvatar(
              radius: 25,
              backgroundColor: Colors.white,
              backgroundImage: AssetImage(imagePath),
            ),
          ),
          const SizedBox(width: 15),
          // Text Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isGradient ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  members,
                  style: TextStyle(
                    fontSize: 13,
                    color: isGradient ? Colors.white70 : Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          // Trailing Icons / Badges
          if (isGradient)
            const Icon(Icons.more_vert, color: Colors.white)
          else if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Text(
                badge,



                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showCreateDialog(BuildContext context, String token) {

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder( // Zaroori hai dialog ke andar state update karne ke liye
          builder: (context, setModalState) {
            return Consumer<GroupProvider>(
              builder: (context, provider, child) {
                return AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  title: const Text("Create New Group"),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // --- IMAGE PICKER SECTION ---
                      GestureDetector(
                        onTap: () async {
                          final ImagePicker picker = ImagePicker();
                          final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                          if (image != null) {
                            setModalState(() => _selectedGroupImage = image);
                          }
                        },
                        child: Container(
                          height: 80,
                          width: 80,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            shape: BoxShape.circle,
                            image: _selectedGroupImage != null
                                ? DecorationImage(
                              image:kIsWeb
                                  ? NetworkImage(_selectedGroupImage!.path) // Web ke liye Blob URL
                                  : FileImage(File(_selectedGroupImage!.path)) as ImageProvider,

                              // FileImage(File(_selectedGroupImage!.path)),
                              fit: BoxFit.cover,
                            )
                                : null,
                          ),
                          child: _selectedGroupImage == null
                              ? const Icon(Icons.camera_alt, color: Color(0xFF126C4B))
                              : null,
                        ),
                      ),
                      const SizedBox(height: 15),

                      TextField(
                        controller: _groupNameController,
                        decoration: const InputDecoration(
                          hintText: "Group Name",
                          border: OutlineInputBorder(),
                        ),
                      ),

                      if (provider.isLoading)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(),
                        ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: provider.isLoading ? null : () {
                        _selectedGroupImage = null; // Reset image on cancel
                        Navigator.pop(context);
                      },
                      child: const Text("Cancel"),
                    ),
                    ElevatedButton(
                      onPressed: provider.isLoading
                          ? null
                          : () async {
                        // Provider mein ab image bhi pass karein
                        await provider.createNewGroup(
                            _groupNameController.text,
                            token,
                            context,
                            _selectedGroupImage // Naya parameter
                        );
                        _selectedGroupImage = null; // Success ke baad reset
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF126C4B)),
                      child: const Text("Create", style: TextStyle(color: Colors.white)),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}