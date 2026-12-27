import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:http/http.dart' as http;

class PropertyMapPicker extends StatefulWidget {
  final String? initialSearchQuery; // "City, District, State" mix karke bhejenge
  final String? address;
  final LatLng? initialPin;
  final bool resolveAddress;
  final Widget? baseLayer;
  final Future<Map<String,dynamic>> Function(LatLng)? reverseLookup;
  const PropertyMapPicker({super.key, this.initialSearchQuery,this.address,this.initialPin,this.resolveAddress=true,this.baseLayer,this.reverseLookup});

  @override
  State<PropertyMapPicker> createState() => _PropertyMapPickerState();
}

class _PropertyMapPickerState extends State<PropertyMapPicker> {
  // The initial viewport is not a selected property location.
  LatLng pickedLocation = const LatLng(20.5937, 78.9629);
  final MapController _mapController = MapController();
  final TextEditingController _searchCont = TextEditingController();
  bool isSearching = false;
  bool _selectionReady=false, _confirming=false;
  String? _lookupError;

  @override
  void initState() {
    super.initState();
    // Agar piche se city/district ka naam aaya hai, toh auto-search karo
    if (widget.initialPin != null) {pickedLocation = widget.initialPin!;_selectionReady=true;}
    if (widget.initialSearchQuery != null && widget.initialPin == null) {

      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _searchAddress(widget.initialSearchQuery!); });
      _searchCont.text=widget.initialSearchQuery!;
    }
  }

  // Free Nominatim API for Search
  Future<void> _searchAddress(String query) async {
    if(query.trim().isEmpty||isSearching||_confirming)return;
    setState(() {isSearching = true;_lookupError=null;});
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
          setState(() {pickedLocation = newPos;_selectionReady=true;});
          return;
        }
      }
      setState(()=>_lookupError='Address not found. Move or tap the map to select a location.');
    } catch (_) {
      if(mounted)setState(()=>_lookupError='Address lookup unavailable. Move or tap the map to select a location.');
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
          IgnorePointer(ignoring:_confirming,child:FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: pickedLocation,
              initialZoom: _selectionReady?15.0:5.0,
              onPositionChanged: (position, hasGesture) {
                if (hasGesture && !_confirming) {
                  setState(() {pickedLocation = position.center;_selectionReady=true;});
                }
              },
              onTap: (_,point) {
                if(_confirming || isSearching)return;
                _mapController.move(point,_mapController.camera.zoom<15?15:_mapController.camera.zoom);
                setState(() {pickedLocation=point;_selectionReady=true;_lookupError=null;});
              },
            ),
            children: [
              widget.baseLayer??TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.spot365.app',
              ),
            ],
          )),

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
                enabled: !_confirming,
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
          const IgnorePointer(child:Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 50),
              child: Icon(Icons.location_on, color: Color(0xFF1B5E20), size: 50),
            ),
          )),

          // 3. CONFIRM BUTTON
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Material(color:Colors.white,borderRadius:BorderRadius.circular(12),child:Padding(padding:const EdgeInsets.all(12),child:Text(
                _lookupError??(_selectionReady?'Review the pin, then confirm this property location.':'Search for the address or move the map to choose the property location.'),
                textAlign:TextAlign.center,style:const TextStyle(color:Colors.black87)))),
              const SizedBox(height:8),
              ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  padding: const EdgeInsets.all(15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
              ),
              onPressed: isSearching || _confirming || !_selectionReady ? null : () async {
                // Snapshot the actual pin before asynchronous address lookup.
                final point=pickedLocation;
                setState(()=>_confirming=true);
                Map<String,dynamic> addressInfo={};
                if(widget.resolveAddress) {
                  try {addressInfo=await (widget.reverseLookup??_getReverseAddress)(point);} catch (_) {}
                }
                if(!context.mounted)return;
                Navigator.pop(context, {
                  'latlng':point,
                  'address':addressInfo['display_name']??'Location Picked',
                  'details':addressInfo['address'],
                });
              },
              child: Text(_confirming?'Confirming…':'Confirm Location', style:const TextStyle(color:Colors.white,fontSize:16)),
              ),
            ]),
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