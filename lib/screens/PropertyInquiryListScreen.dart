import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spot365/providers/auth_provider.dart';
import 'package:spot365/screens/EnquiryChatbox.dart';
import 'package:spot365/services/auth_api.dart';
import 'dart:ui';

import 'package:spot365/services/property_chat_service.dart';
import 'package:spot365/components/ad_banner.dart';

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
    final provider = Provider.of<AuthProvider>(context, listen: false);
    final userData = await AuthApi.getAuthUser(provider.getToken!);
print("${userData}");
    // 1. Apni ID nikalein (SharedPreferences se ya jahan aapne save ki ho)
    //myId = userData?.id; // Make sure login ke waqt 'user_id' save kiya ho
    if (userData != null) {
      setState(() {
        // Brackets use karein kyunki userData ek Map<String, dynamic> hai
        myId = userData['id'];
      });
    }
    // 2. Service call karein
    // Maan lete hain widget.property['id'] aapko mil raha hai
    final data = await PropertyChatService().fetchUserInquiryList(
        widget.token,
        widget.property['id']
    );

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
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      body: CustomScrollView(
        slivers: [
          // Dynamic Header with Property Info
          SliverAppBar(
            expandedHeight: 120.0,
            floating: false,
            pinned: true,
            backgroundColor: const Color(0xFF1B5E20),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                "Inquiries: ${widget.property['title']}",
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1B5E20), Color(0xFFB066FE)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),

          // List of Users
          SliverPadding(
            padding: const EdgeInsets.all(15),
            sliver: isLoading
                ? const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator()))
                : inquiryUsers.isEmpty
                ? SliverToBoxAdapter(child: _buildEmptyState())
                : SliverList(
              delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildInquiryTile(inquiryUsers[index]),
                childCount: inquiryUsers.length,
              ),
            ),
          ),
          SliverToBoxAdapter(child: AppAdBanner(placement: 'chat_list_inline', token: widget.token)),
        ],
      ),
    );
  }

  Widget _buildInquiryTile(dynamic chat) {
    // 1. Sahi naam nikalein (sender ya receiver mein se check karke)
    final String userName = _getOtherUserName(chat);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Hero(
          tag: 'chat-${chat['id']}',
          child: CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xFF1B5E20).withOpacity(0.1),
            child: Text(
              userName.isNotEmpty ? userName[0].toUpperCase() : "?",
              style: const TextStyle(
                color: Color(0xFF1B5E20),
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),
        ),
        title: Text(
          userName,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            chat['last_message']?['preview'] ?? "",
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ),
        // --- FIX: Overflow handle karne ke liye min size aur thoda compact design ---
        trailing: Column(
          mainAxisSize: MainAxisSize.min, // Yeh vertical overflow ko rokega
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text(
              "Recent",
              style: TextStyle(fontSize: 10, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(6), // Padding thodi kam ki
              decoration: const BoxDecoration(
                color: Color(0xFF1B5E20),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_right,
                color: Colors.white,
                size: 16, // Size thoda optimize kiya
              ),
            ),
          ],
        ),
        onTap: () {
          int receiverId = chat['counterpart']['id'];
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EnquiryChatbox(
                conversationId: chat['id'],
                propertyId: chat['property_id'],
                receiverId: receiverId,
                userName: userName, // Filtered name jo tile pe dikh raha hai
                token: widget.token,
                myId: myId!,
              ),
            ),
          );
         // print("Opening chat with $userName");
          // Yahan aap apna Private Inquiry Modal ya Screen call kar sakte hain
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 100),
        Icon(Icons.chat_bubble_outline, size: 100, color: Colors.grey.shade300),
        const SizedBox(height: 20),
        const Text(
          "No inquiries found",
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey),
        ),
        const Text("Don't worry, buyers will reach out soon!"),
      ],
    );
  }
}
