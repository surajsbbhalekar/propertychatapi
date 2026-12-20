import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/property_provider.dart';
import 'package:spot365/elements/property_widget_element.dart';
import 'package:spot365/screens/PropertyInquiryListScreen.dart';
import 'package:spot365/services/api_urls.dart';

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
    // 1. Token read karein
    String? savedToken = await Authtokenuser.getToken();
    if (savedToken != null) {
      setState(() {
        token = savedToken;
      });
      Future.microtask(() =>
          Provider.of<PropertyProvider>(context, listen: false)
              .fetchMyWishlist(token!)
      );
      // 2. Provider ke through groups fetch karein
      // listen: false zaroori hai kyunki hum build method ke bahar hain

    } else {
      // Agar token nahi milta toh login par bhej sakte hain
      print("Token not found");
    }}
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),
      appBar: AppBar(
        title: const Text("My Wishlist", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _buildPropertyList(),
    );
  }

  Widget _buildPropertyList() {
    return Consumer<PropertyProvider>(
      builder: (context, provider, child) {
        // Yahan 'wishlistProperties' use karein taaki main list kharab na ho
        final items = provider.wishlistProperties;

        if (provider.isLoading && items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (items.isEmpty) {
          return const Center(
            child: Text("No liked properties yet!", style: TextStyle(color: Colors.grey)),
          );
        }

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.only(top: 10),
          itemCount: items.length + (provider.isLoading ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == items.length) {
              return const Padding(
                padding: EdgeInsets.all(8.0),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final property = items[index];
            return

              buildPropertyPostCard(
              context: context,
              property: property,

              onDelete: (selectedProperty) {
                provider.removeFromWishlist(token!, property['id']);

              },
            );
          },
        );
      },
    );
  }
   Widget buildPropertyPostCard({
    required BuildContext context,
    required dynamic property,
    required Function(dynamic) onDelete, // Wishlist se hatane ke liye
  }) {
    // 1. Images list handle karein
    List<dynamic> images = [];
    if (property['property_images'] != null) {
      images = property['property_images'] is String
          ? jsonDecode(property['property_images'])
          : property['property_images'];
    }

    const String baseUrl = ApiUrls.domainbaseUrl;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 15,
            offset: const Offset(0, 5),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- IMAGE & CROSS ICON STACK ---
          Stack(
            children: [
              // Image Slider
              if (images.isNotEmpty)
                SizedBox(
                  height: 200,
                  width: double.infinity,
                  child: PageView.builder(
                    itemCount: images.length,
                    itemBuilder: (context, index) {
                      return ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                        child: Image.network(
                          Uri.tryParse(images[index].toString())?.hasAbsolutePath == true
                              ? images[index].toString() : "$baseUrl/${images[index]}",
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, err, stack) => Container(
                            color: Colors.grey[200],
                            child: const Icon(Icons.broken_image, color: Colors.grey),
                          ),
                        ),
                      );
                    },
                  ),
                )
              else
                Container(
                  height: 180,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: const Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
                ),

              // --- RIGHT TOP CROSS ICON ---
              Positioned(
                top: 10,
                right: 10,
                child: GestureDetector(
                  onTap: () => onDelete(property),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5), // Glassmorphism effect
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withOpacity(0.5), width: 1.5),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // --- PROPERTY DETAILS ---
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        property['title'],
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      "${property['price']} ${property['price_type']}",
                      style: const TextStyle(
                        color: Color(0xFF1B5E20),
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        property['address'],
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Specs Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    _specItem(Icons.king_bed_outlined, "${property['bedrooms']}"),
                    const SizedBox(width: 15),
                    _specItem(Icons.bathtub_outlined, "${property['bathrooms']}"),
                    const SizedBox(width: 15),
                    _specItem(Icons.square_foot_outlined, "${property['area']} ${property['area_type']}"),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _specItem(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        SizedBox(width: 4),
        Text(label, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
      ],
    );
  }
  // Dummy methods for UI stability
  void _showPrivateInquiry(BuildContext context, dynamic property) {
    print("Opening chat for ${property['id']}");
  }
}
