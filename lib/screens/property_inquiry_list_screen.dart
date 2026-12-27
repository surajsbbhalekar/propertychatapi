import 'package:flutter/material.dart';
import 'package:spot365/screens/enquiry_chatbox.dart';
import 'package:spot365/services/auth_api.dart';

import 'package:spot365/services/property_chat_service.dart';
import 'package:spot365/components/ad_banner.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';

class PropertyInquiryListScreen extends StatefulWidget {
  final dynamic property;
  final String token;
  const PropertyInquiryListScreen({super.key, required this.property,required this.token});

  @override
  State<PropertyInquiryListScreen> createState() => _PropertyInquiryListScreenState();
}

class _PropertyInquiryListScreenState extends State<PropertyInquiryListScreen> {
  bool isLoading = false; // Isse true kar dena jab API call ho
  List<dynamic> inquiryUsers = [];
  int? myId;
  // Dummy data for UI testing (Baad mein API se replace karein)
  /*List<dynamic> inquiryUsers = [
    {'id': 1, 'name': 'Zeeshan Ali', 'last_msg': 'Is this still available?', 'time': '2m ago'},
    {'id': 2, 'name': 'Hamza Khan', 'last_msg': 'Price negotiable?', 'time': '1h ago'},
    {'id': 3, 'name': 'Sara Malik', 'last_msg': 'I want to visit tomorrow.', 'time': '5h ago'},
  ];*/
  @override
  void initState() {
    super.initState();
    _fetchInquiries();
  }

  Future<void> _fetchInquiries() async {
    setState(() => isLoading = true);
    final userData = await AuthApi.getAuthUser(widget.token);

    // 1. Apni ID nikalein (SharedPreferences se ya jahan aapne save ki ho)
    //myId = userData?.id; // Make sure login ke waqt 'user_id' save kiya ho
    if (!mounted) return;
    if (userData != null) {
      setState(() {
        // Brackets use karein kyunki userData ek Map<String, dynamic> hai
        myId = int.tryParse(userData['id'].toString());
      });
    }
    // 2. Service call karein
    // Maan lete hain widget.property['id'] aapko mil raha hai
    final data = await PropertyChatService().fetchUserInquiryList(
        widget.token,
        widget.property['id']
    );

    if (!mounted) return;
    setState(() {
      inquiryUsers = data;
      isLoading = false;
    });
  }

  // --- Sahi naam nikalne ka logic ---
  String _getOtherUserName(dynamic chat) {
    return chat['counterpart']?['name']?.toString() ?? "Unknown User";
  }
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Property inquiries')),
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
        child: Column(children: [
          ListTile(leading: CircleAvatar(backgroundColor: scheme.primaryContainer, child: Icon(Icons.apartment_outlined, color: scheme.onPrimaryContainer)),
            title: Text(widget.property['title']?.toString() ?? 'Property', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${inquiryUsers.length} conversations'),
            trailing: IconButton(tooltip: 'Refresh', onPressed: isLoading ? null : _fetchInquiries, icon: const Icon(Icons.refresh))),
          const Divider(height: 1),
          if (isLoading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: RefreshIndicator(onRefresh: _fetchInquiries,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
              if (!isLoading && inquiryUsers.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Column(children: [
                CircleAvatar(radius: 36, backgroundColor: scheme.primaryContainer, child: Icon(Icons.chat_bubble_outline, color: scheme.primary, size: 32)),
                const SizedBox(height: 16), const Text('No inquiries yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ])),
              for (final chat in inquiryUsers) ...[_buildInquiryTile(chat), const Divider(height: 1)],
              AppAdBanner(placement: 'chat_list_inline', token: widget.token),
            ]),
          )),
        ]),
      ))),
    );
  }

  Widget _buildInquiryTile(dynamic chat) {
    final scheme = Theme.of(context).colorScheme;
    final userName = _getOtherUserName(chat);
    final receiverId = int.tryParse(chat['counterpart']?['id']?.toString() ?? '');
    final conversationId = int.tryParse(chat['id']?.toString() ?? '');
    final propertyId = int.tryParse((chat['property_id'] ?? widget.property['id']).toString());
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      leading: CircleAvatar(radius: 24, backgroundColor: scheme.primaryContainer,
        child: Text(userName.isNotEmpty ? userName[0].toUpperCase() : '?',
          style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700))),
      title: Text(userName, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(chat['last_message']?['preview']?.toString() ?? 'Start a conversation', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: myId == null || receiverId == null || conversationId == null || propertyId == null ? null :
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChangeNotifierProvider(
          create: (_) => ChatProvider(), child: EnquiryChatbox(
            conversationId: conversationId, propertyId: propertyId, receiverId: receiverId,
            userName: userName, token: widget.token, myId: myId!,
            propertyTitle: widget.property['title']?.toString(),
          ),
        ))),
    );
  }
}
