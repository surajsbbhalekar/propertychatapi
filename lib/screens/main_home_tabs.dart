import 'dart:io';
import 'dart:async';
import '../services/chat_service.dart';
import '../services/chat_push_service.dart';
import 'package:spot365/screens/chat_inbox_screen.dart';
import 'package:spot365/screens/announcements_screen.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/group_provider.dart';
import 'package:spot365/screens/profile_screen.dart';
import '../ui/spot_mobile.dart';
import 'property_list_screen.dart';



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
  XFile? _selectedGroupImage;
  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initData();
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
    }
  }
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
    _groupNameController.dispose();
    super.dispose();
  }
  void _navigate(int index) => setState(() => _selectedIndex = index);

  Widget _screen() {
    switch (_selectedIndex) {
      case 2:
        return token.isEmpty ? const Center(child: CircularProgressIndicator()) : AnnouncementsScreen(token: token);
      case 3:
        return const ProfileScreen();
      default:
        return ChatInboxScreen(
          key: ValueKey(_selectedIndex),
          groupsOnly: _selectedIndex == 1,
          onCreateGroup: token.isEmpty ? null : () => _showCreateDialog(context, token),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screen(),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null : SpotMobileNavigation(selectedIndex: _selectedIndex, onChanged: _navigate),
    );
  }

  Future<void> _showCreateDialog(BuildContext context, String token) async {
    _groupNameController.clear();
    _selectedGroupImage = null;
    final created = await showDialog<Map<String,dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder( // Zaroori hai dialog ke andar state update karne ke liye
          builder: (context, setModalState) {
            return Consumer<GroupProvider>(
              builder: (context, provider, child) {
                return AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  scrollable: true,
                  title: const Text("Create group"),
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

                      Text('Public group · Anyone can join instantly.', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 12),
                      TextField(
                        maxLength: 255,
                        controller: _groupNameController,
                        decoration: const InputDecoration(
                          hintText: "Group name",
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
                        final name = _groupNameController.text.trim();
                        if (name.isEmpty) return;
                        await provider.createNewGroup(
                            name,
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
    if (!mounted || created == null) return;
    _groupNameController.clear();
    _selectedGroupImage = null;
    await Navigator.push(this.context, MaterialPageRoute(builder: (_) => PropertyListScreen(group: created, token: token)));
  }
}
