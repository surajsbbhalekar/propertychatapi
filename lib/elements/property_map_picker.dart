import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:http/http.dart' as http;

class PropertyMapPicker extends StatefulWidget {
  final String? initialSearchQuery; // "City, District, State" mix karke bhejenge
final String? address;
  final LatLng? initialPin;
  const PropertyMapPicker({super.key, this.initialSearchQuery,this.address,this.initialPin});

  @override
  State<PropertyMapPicker> createState() => _PropertyMapPickerState();
}

class _PropertyMapPickerState extends State<PropertyMapPicker> {
  LatLng pickedLocation = const LatLng(19.0760, 72.8777); // Default Mumbai
  final MapController _mapController = MapController();
  final TextEditingController _searchCont = TextEditingController();
  bool isSearching = false;

  @override
  void initState() {
    super.initState();
    // Agar piche se city/district ka naam aaya hai, toh auto-search karo
    if (widget.initialPin != null) pickedLocation = widget.initialPin!;
    if (widget.initialSearchQuery != null && widget.initialPin == null) {

      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _searchAddress(widget.initialSearchQuery!); });
      _searchCont.text=widget.initialSearchQuery!;
    }
  }

  // Free Nominatim API for Search
  Future<void> _searchAddress(String query) async {
    if(query.trim().isEmpty||isSearching)return;
    setState(() => isSearching = true);
    String finalQuery = query;
    //if (!query.toLowerCase().contains("india")) {
     // finalQuery = "$query, Maharashtra, India";
     // finalQuery = "$query, Maharashtra, India";
    //}
    try {
      final url = Uri.https('nominatim.openstreetmap.org','/search',{'q':finalQuery,'format':'json','limit':'1','countrycodes':'in'});
      final response = await http.get(url).timeout(const Duration(seconds:15));
      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data.isNotEmpty) {
          double lat = double.parse(data[0]['lat']);
          double lon = double.parse(data[0]['lon']);
          LatLng newPos = LatLng(lat, lon);

          _mapController.move(newPos, 15.0); // Map ko move karo
          setState(() => pickedLocation = newPos);
        }
      }
    } catch (_) {
      // Preserve the last selected pin on lookup failure.
    } finally {
      if (mounted) setState(() => isSearching = false);
    }
  }

  @override
  void dispose() {
    _searchCont.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: pickedLocation,
              initialZoom: 15.0,
              onPositionChanged: (position, hasGesture) {
                if (hasGesture) {
                  setState(() => pickedLocation = position.center);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.spot365.app',
              ),
            ],
          ),

          // 1. TOP SEARCH BAR (Glassy Look)
          // 1. TOP SEARCH BAR (Back Button Integrated)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10, // Safe area ke hisab se padding
            left: 15,
            right: 15,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95), // Thoda aur solid glassy look
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  )
                ],
              ),
              child: TextField(
                controller: _searchCont,
                decoration: InputDecoration(
                  hintText: "Search Area, Colony...",
                  border: InputBorder.none,
                  // --- BACK BUTTON YAHAN AA GAYA ---
                  prefixIcon: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.black87),
                    onPressed: () => Navigator.pop(context),
                  ),
                  suffixIcon: isSearching
                      ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                      : IconButton(
                    icon: const Icon(Icons.search, color: Color(0xFF1B5E20)),
                    onPressed: () => _searchAddress(_searchCont.text),
                  ),
                ),
                onSubmitted: (v) => _searchAddress(v),
              ),
            ),
          ),
          // 2. FIXED CENTER PIN
          const Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 35),
              child: Icon(Icons.location_on, color: Color(0xFF1B5E20), size: 50),
            ),
          ),

          // 3. CONFIRM BUTTON
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  padding: const EdgeInsets.all(15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
              ),
              onPressed:isSearching ? null : () async {
                setState(() => isSearching = true); // Loader dikhane ke liye

                // 1. Reverse Geocoding call yahi pe kar lo
                final addressInfo = await _getReverseAddress(pickedLocation);
                if (!context.mounted) return;

                // 2. Map wapas bhej rahe hain (Lat, Lng aur Address ke saath)
                Navigator.pop(context, {
                  'latlng': pickedLocation,
                  'address': addressInfo['display_name'] ?? 'Location Picked',
                  'details': addressInfo['address'],
                });
              },

              // ()=> Navigator.pop(context, pickedLocation),
              child: const Text("Confirm Location", style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ),

          // Back Button

        ],
      ),
    );
  }
  Future<Map<String,dynamic>> _getReverseAddress(LatLng loc) async {
    try {
      final url = 'https://nominatim.openstreetmap.org/reverse?format=json&lat=${loc.latitude}&lon=${loc.longitude}&zoom=18&addressdetails=1';
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds:15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map) return Map<String,dynamic>.from(data);
      }
    } catch (_) {
      // The pin remains usable if reverse geocoding is unavailable.
    }
    return {};
  }
}