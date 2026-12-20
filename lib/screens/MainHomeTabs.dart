import 'dart:io';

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
import 'package:spot365/screens/AuthScreen.dart';
import 'package:spot365/screens/SearchHomeScreen.dart';
import 'package:spot365/screens/wish_list.dart';



class MainHomeTabs extends StatefulWidget {
  const MainHomeTabs({super.key});

  @override
  State<MainHomeTabs> createState() => _PropertyChatScreenState();
}

class _PropertyChatScreenState extends State<MainHomeTabs> {
  int _selectedIndex = 0;
  String token ="";
  final TextEditingController _groupNameController = TextEditingController();
  final TextEditingController _searchcontroller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late List<Widget> _pages;
  XFile? _selectedGroupImage;
  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    _initData();
    _scrollController.addListener(_scrollListener);
    _pages = [
      HomeWidget(), // Index 0: Home
      SearchHomeScreen(),//const Center(child: Text("Search Screen")), // Index 1: Search
       WishlistScreen(), // Index 2: Wishlist (Apni file import karein)
      ProfileScreen()//const Center(child: Text("Profile Screen")), // Index 3: Account
    ];
  }

  void _scrollListener() async{
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.9) {
      final provider = Provider.of<GroupProvider>(context, listen: false);
      if (!provider.isLoading) {
      await  provider.loadMoreGroups(token);
      }
    }
  }

  Future<void> _initData() async {
    // 1. Token read karein
    String? savedToken = await Authtokenuser.getToken();
    print("saved tkn ${savedToken}");
    if (savedToken != null) {
      setState(() {
        token = savedToken;
      });

      // 2. Provider ke through groups fetch karein
      // listen: false zaroori hai kyunki hum build method ke bahar hain
      Future.microtask(() =>
          Provider.of<GroupProvider>(context, listen: false).initGroups(token)
      );
    } else {
      // Agar token nahi milta toh login par bhej sakte hain
      print("Token not found");
    }}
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
                  "Spot360",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1B2E),
                    letterSpacing: 1.2,
                  ),
                ),

                // --- RIGHT SIDE: Icons (Profile + Notification) ---
                Row(
                  children: [
                    // Profile & Logout Menu
                    PopupMenuButton<String>(
                      offset: const Offset(0, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      onSelected: (value) {
                        if (value == 'profile') {
                          print("Navigate to Profile");
                        } else if (value == 'logout') {
                          Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(builder: (context) => const AuthScreen()),
                                  (route) => false
                          );
                        }
                      },
                      itemBuilder: (BuildContext context) => [
                        const PopupMenuItem<String>(
                          value: 'profile',
                          child: ListTile(
                            leading: Icon(Icons.person_outline, color: Colors.deepPurple),
                            title: Text('Profile'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        const PopupMenuItem<String>(
                          value: 'logout',
                          child: ListTile(
                            leading: Icon(Icons.logout, color: Colors.redAccent),
                            title: Text('Logout'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.deepPurple, width: 2),
                        ),
                        child: const CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.transparent,
                          backgroundImage: AssetImage('avatar.png'),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // Notification Icon
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: const Icon(Icons.notifications_none, size: 20, color: Colors.grey),
                    ),
                  ],
                ),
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
      backgroundColor: const Color(0xFFF8F9FE), // Light grayish-blue background
      body: _pages[_selectedIndex]
      //HomeWidget()
      ,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: FloatingActionButton(
          onPressed: () {
           // _showCreateGroupDialog(context);
            _showCreateDialog(context,token);
          },
          backgroundColor: const Color(0xFF1B5E20), // Purple Color
          elevation: 6,
          shape: const CircleBorder(), // Isse perfect circle banega
          child: const Icon(Icons.add, color: Colors.white, size: 28),
        ),

      // --- BOTTOM NAVIGATION BAR ---
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.deepPurple,
        unselectedItemColor: Colors.grey,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Search'),
          BottomNavigationBarItem(icon: Icon(Icons.favorite_border), label: 'Wishlist'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Account'),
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
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20)),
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
          colors: [Color(0xFF9D88F2), Color(0xFF1B5E20)],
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
                color: isGradient ? Colors.white.withOpacity(0.5) : Colors.deepPurple.shade200,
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
                color: Colors.deepPurple.withOpacity(0.1),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Text(
                badge,



                style: const TextStyle(
                  color: Colors.deepPurple,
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
                              ? const Icon(Icons.camera_alt, color: Color(0xFF1B5E20))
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
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20)),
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