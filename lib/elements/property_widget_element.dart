import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:spot365/services/api_urls.dart';
import 'package:spot365/model/property_image_moderation.dart';

class PropertyWidgetElement {

  // 1. Main Property Card Function
  static Widget buildPropertyCard({
    required BuildContext context,
    required String title,
    required String members,
    required bool isGradient,
    required bool isOwner,
    String? imagePath,
    String? badge,
    VoidCallback? onTap,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;


    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Background Layer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                // SIMILAR LOOK FIX: Sabhi cards ko light green tint diya hai
                color: isDark
                    ? (isOwner ? const Color(0xFF1E2A20) : const Color(0xFF1A1C1E))
                    : const Color(0xFFE8F5E9).withValues(alpha: 0.5), // Sabke liye same base
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  // Border color ko bhi green tone mein rakha hai consistent look ke liye
                  color: const Color(0xFF22BE0D).withValues(alpha: isDark ? 0.3 : 0.2),
                  width: 1.2,
                ),
                boxShadow: [
                  if (!isDark)
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                    ),
                ],
              ),
              child: Row(
                children: [
                  // Avatar Container
                  Container(
                    height: 60,
                    width: 60,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Center(
                      child: (imagePath != null && imagePath.isNotEmpty)
                          ? ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset(imagePath, fit: BoxFit.cover),
                      )
                          : const Icon(
                        Icons.home_work_rounded,
                        color: Color(0xFF22BE0D),
                        size: 30,
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Text Section
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF1A1C1E),
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(Icons.verified_rounded,
                                size: 14, color: Color(0xFF22BE0D)),
                            const SizedBox(width: 6),
                            Text(
                              "$members ", // FIX: "members members" double nahi hoga ab
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white60 : Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Right Side Badge
                  if (badge != null)
                    Container(
                      height: 28,
                      width: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22BE0D),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF22BE0D).withValues(alpha: 0.4),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Admin Tag - Sirf isOwner true hone par dikhega
            if (isOwner)
              Positioned(
                top: -8,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22BE0D),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: isDark ? const Color(0xFF1A1C1E) : Colors.white,
                        width: 2
                    ),
                  ),
                  child: const Text(
                    "ADMIN",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }






  // 2. Future Function: Group Info BottomSheet (Example of adding more functions)
  static void showGroupDetails(BuildContext context, dynamic groupData) {
    // Yahan hum group ki details dikhane ka function add karenge baad mein
  }

static Widget buildChatBubble(String text, bool isMe) {
  return Align(
    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: isMe ? const Color(0xFF1B5E20) : Colors.grey[200],
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(15),
          topRight: const Radius.circular(15),
          bottomLeft: Radius.circular(isMe ? 15 : 2),
          bottomRight: Radius.circular(isMe ? 2 : 15),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(color: isMe ? Colors.white : Colors.black87),
      ),
    ),
  );
}
  static Widget buildPropertyPostCard({
    required BuildContext context,
    required dynamic property,
    required VoidCallback onLike,
    required VoidCallback onChat,
    required Function(dynamic) onEdit,
    required Function(dynamic) onDelete,
    required Function(dynamic) onViewInquiries,
  }) {
    bool canManage = property['is_deletable'] ?? false;

    // 1. Images list handle karein
    List<dynamic> images = [];
    if (property['property_images'] != null) {
      // Agar Laravel se string/json aa raha hai toh decode karein, warna direct list use karein
      images = property['property_images'] is String
          ? jsonDecode(property['property_images'])
          : property['property_images'];
    }

    // Base URL for images
    const String baseUrl =ApiUrls.domainbaseUrl;
    final moderation = (property['image_moderation'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>().map(PropertyImageModeration.fromJson).toList();

    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Property Header (Price & Menu)
          ListTile(
            leading: const CircleAvatar(
                backgroundColor: Color(0xFF1B5E20),
                child: Icon(Icons.home, color: Colors.white)
            ),
            title: Text(property['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(property['address']),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    "${property['price']} ${property['price_type']}",
                    style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 14)
                ),
                if (canManage)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    onSelected: (val) => val == 'edit' ? onEdit(property) : onDelete(property),
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'edit', child: Text("Edit")),
                      const PopupMenuItem(value: 'delete', child: Text("Delete")),
                    ],
                  ),
              ],
            ),
          ),

          // --- 2. IMAGE SLIDER SECTION ---
          if (images.isNotEmpty)
            SizedBox(
              height: 200,
              width: double.infinity,
              child: PageView.builder(
                itemCount: images.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        Uri.tryParse(images[index].toString())?.hasAbsolutePath == true
                            ? images[index].toString() : "$baseUrl/${images[index]}",
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, err, stack) => Container(
                          color: Colors.grey[200],
                          child: const Icon(Icons.broken_image, color: Colors.grey),
                        ),
                      ),
                    ),
                  );
                },
              ),
            )
          else
          // Placeholder agar image na ho
            Container(
              height: 150,
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 15),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
            ),
          if (moderation.any((item) => !item.isApproved))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: moderation.where((item) => !item.isApproved).map((item) =>
                  Text(item.displayMessage, style: const TextStyle(color: Colors.orange, fontSize: 12))
                ).toList(),
              ),
            ),

          const SizedBox(height: 10),

          // Description
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Text(property['description'] ?? '', maxLines: 3, overflow: TextOverflow.ellipsis),
          ),

          // Specs Row
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _specItem(Icons.king_bed, "${property['bedrooms']} Beds"),
                _specItem(Icons.bathtub, "${property['bathrooms']} Baths"),
                _specItem(Icons.square_foot, "${property['area']} ${property['area_type']}"),
              ],
            ),
          ),

          const Divider(height: 1),

          // Buttons Row
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: onLike,
                  // Agar is_liked true hai toh bhara hua heart (favorite), warna border wala
                  icon: Icon(
                    property['is_liked'] == 1 ? Icons.favorite : Icons.favorite_border,
                    color: Colors.red,
                  ),
                  // Text ko bhi bold ya color change kar sakte hain (Optional)
                  label: Text(
                    "Like",
                    style: TextStyle(
                      color: property['is_liked'] == 1 ? Colors.red : Colors.grey[700],
                      fontWeight: property['is_liked'] == 1 ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 30, child: VerticalDivider(width: 1)),
              Expanded(
                child: TextButton.icon(
                  // --- AGAR OWNER HAI TO INQUIRIES DIKHAYEIN ---
                  onPressed: canManage
                      ? () => onViewInquiries(property)
                      : onChat,
                  icon: Icon(
                      canManage ? Icons.quickreply_outlined : Icons.chat_bubble_outline,
                      color: const Color(0xFF1B5E20)
                  ),
                  label: Text(
                    canManage
                        ? "Inquiries (${property['unique_inquiries_count'] ?? 0})"
                        : "Chat with Owner",
                    style: TextStyle(
                        fontWeight: canManage ? FontWeight.bold : FontWeight.normal,
                        color: const Color(0xFF1B5E20)
                    ),
                  ),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  static Widget _specItem(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        SizedBox(width: 4),
        Text(label, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
      ],
    );
  }


}
