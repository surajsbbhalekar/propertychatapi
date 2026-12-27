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
import '../providers/theme_provider.dart';
import '../ui/spot_theme.dart';
import '../ui/spot_mobile.dart';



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

  static const _labels = ['Chats', 'Groups', 'Announcements', 'Profile'];
  static const _icons = [Icons.chat_bubble_outline, Icons.groups_outlined,
    Icons.campaign_outlined, Icons.person_outline];
  static const _selectedIcons = [Icons.chat_bubble, Icons.groups,
    Icons.campaign, Icons.person];

  Widget _destination(int index, {required bool desktop}) {
    final selected = _selectedIndex == index;
    return Semantics(
      selected: selected,
      button: true,
      label: _labels[index],
      child: Tooltip(message: _labels[index], child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _navigate(index),
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: desktop ? 7 : 2, vertical: 3),
          padding: EdgeInsets.symmetric(vertical: desktop ? 13 : 8, horizontal: desktop ? 1 : 2),
          decoration: BoxDecoration(
            color: selected ? Colors.white.withValues(alpha: .17) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(selected ? _selectedIcons[index] : _icons[index],
              size: desktop ? 25 : 23, color: Colors.white),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, child: Text(_labels[index],
              style: TextStyle(color: selected ? Colors.white : const Color(0xffc6e4d8),
                fontSize: desktop ? 10 : 11, fontWeight: selected ? FontWeight.w700 : FontWeight.w500))),
          ]),
        ),
      )),
    );
  }

  Widget _desktopRail() {
    return SizedBox(width: 86, child: ColoredBox(color: SpotTheme.rail, child: SafeArea(
      child: Column(children: [
        const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Column(children: [
          Icon(Icons.home_work_outlined, color: Colors.white, size: 31),
          SizedBox(height: 5),
          Text('Spot365', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
        ])),
        Expanded(child: SingleChildScrollView(child: Column(children: [
          for (var i = 0; i < 4; i++) _destination(i, desktop: true),
        ]))),
        IconButton(tooltip: 'Change theme', onPressed: context.read<ThemeProvider>().toggleTheme,
          icon: Icon(context.watch<ThemeProvider>().isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, color: Colors.white)),
        const SizedBox(height: 8),
        IconButton(tooltip: 'Your profile', onPressed: () => _navigate(3),
          icon: const CircleAvatar(radius: 17, backgroundColor: Color(0xffd9f4e5), child: Icon(Icons.person_outline, color: SpotTheme.rail, size: 21))),
        const SizedBox(height: 10),
      ]),
    )));
  }

  Widget _screen({required bool desktop}) {
    switch (_selectedIndex) {
      case 2:
        return token.isEmpty ? const Center(child: CircularProgressIndicator()) : AnnouncementsScreen(token: token);
      case 3:
        return const ProfileScreen();
      default:
        return ChatInboxScreen(
          key: ValueKey(_selectedIndex),
          groupsOnly: _selectedIndex == 1,
          mobileLayout: !desktop,
          onCreateGroup: token.isEmpty ? null : () => _showCreateDialog(context, token),
          onAnnouncements: () => _navigate(2),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, bounds) {
      final desktop = SpotLayout.desktop(bounds.maxWidth);
      return Scaffold(
        body: desktop ? Row(children: [_desktopRail(), Expanded(child: _screen(desktop: true))]) : _screen(desktop: false),
        bottomNavigationBar: desktop || MediaQuery.viewInsetsOf(context).bottom > 0 ? null : SpotMobileNavigation(selectedIndex: _selectedIndex, onChanged: _navigate),
      );
    });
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

                      TextField(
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