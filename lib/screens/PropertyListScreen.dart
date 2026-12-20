import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:spot365/components/ad_banner.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:spot365/elements/PropertyMapPicker.dart';
import 'package:spot365/providers/auth_provider.dart';
import 'package:spot365/providers/group_provider.dart';
import 'package:spot365/providers/property_provider.dart';
import 'package:spot365/screens/PropertyInquiryListScreen.dart';
import 'package:spot365/services/api_urls.dart';
import 'package:spot365/services/auth_api.dart';
import 'package:spot365/services/location_service.dart';
import 'package:spot365/services/property_chat_service.dart';
import 'package:spot365/services/property_service.dart';
import '../../elements/property_widget_element.dart';
import 'package:http/http.dart' as http;
class PropertyListScreen extends StatefulWidget {
  final dynamic group;
  final String token;

  const PropertyListScreen({super.key, required this.group, required this.token});

  @override
  State<PropertyListScreen> createState() => _PropertyListScreenState();
}

class _PropertyListScreenState extends State<PropertyListScreen> {
  final ScrollController _scrollController = ScrollController();
  int? myId;
  bool isMember = false;
  bool isCheckingMembership = true;
  bool isJoining = false;
  String? membershipStatus;
  String? SelectCityName="";
  int? selectedLocalityId=0;
  int? selectedCityId=0;
  @override
  void initState() {
    super.initState();
    _verifyMembership();
    authuserdata();
    /*Future.microtask(() =>
        Provider.of<PropertyProvider>(context, listen: false).initProperties(widget.token, widget.group['id'])
    );

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.9) {
        Provider.of<PropertyProvider>(context, listen: false).fetchProperties(widget.token, widget.group['id']);
      }
    });*/
  }

  Future<void> _verifyMembership() async {
    // Agar user khud owner hai toh wo by default member hai
    if (widget.group['is_my_group'] == 1) {
      setState(() { isMember = true; isCheckingMembership = false; });
      _loadProperties();
      return;
    }

    // Service call to check membership
    final status = await PropertyService().getGroupMembershipStatus(widget.token, widget.group['id']);
    setState(() {
      membershipStatus = status;
      isMember = status == 'approved';
      isCheckingMembership = false;
    });

    if (isMember) {
      _loadProperties();
    }
  }
  void authuserdata() async {
    print("hit");
    final provider = Provider.of<AuthProvider>(context, listen: false);
    final userData = await AuthApi.getAuthUser(provider.getToken!);
    print(" user data${userData}");
    // 1. Apni ID nikalein (SharedPreferences se ya jahan aapne save ki ho)
    //myId = userData?.id; // Make sure login ke waqt 'user_id' save kiya ho
    if (userData != null) {
      setState(() {
        // Brackets use karein kyunki userData ek Map<String, dynamic> hai
        myId = userData['id'];
      });
    }
  }
  void _loadProperties() {
    Future.microtask(() =>
        Provider.of<PropertyProvider>(context, listen: false).initProperties(widget.token, widget.group['id'])
    );
  }

  // Join Group Function
  Future<void> _handleJoin() async {
    setState(() => isJoining = true);
    final status = await PropertyService().joinGroup(widget.token, widget.group['id']);
    setState(() {
      membershipStatus = status;
      isMember = status == 'approved';
      isJoining = false;
    });
    if (isMember) {
      _loadProperties();
    } else if (mounted && status == 'pending') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Join request sent. Waiting for owner approval.')),
      );
    }
  }

  void _confirmDeleteGroup(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Entire Group?"),
        content: const Text("Warning: This will permanently delete all posts, images, and messages associated with this group. Are you sure you want to proceed?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              // API Call to delete group
              bool success = await PropertyService().deleteGroup(widget.token, widget.group['id']);
              if (success) {
                Navigator.pop(context); // Dialog band
                Navigator.pop(context); // Screen se bahar (MainHomeTabs par)

                // Provider ko refresh karein taaki list se group gayab ho jaye
                Provider.of<GroupProvider>(context, listen: false).initGroups(widget.token);
              }
            },
            child: const Text("Delete Everything", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  void _confirmLeaveDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Leave Group?"),
        content: const Text("Are you sure you want to leave this group?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(context);
              bool success = await PropertyService().leaveGroup(widget.token, widget.group['id']);
              if (success) {
                setState(() {
                  isMember = false; // Turant UI change ho jayega aur Join View dikhega
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("You have left the group")),
                );
              }
            },
            child: const Text("Leave", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    if (isCheckingMembership) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    bool isOwner = widget.group['is_my_group'] == 1;

    return Scaffold(
      appBar:
      AppBar(
        title: Text(widget.group['name']),
        actions: [
          if (isOwner)
            // Sirf owner ko Delete dikhao
        PopupMenuButton(
        onSelected: (v) => _confirmDeleteGroup(context),
    itemBuilder: (context) => [const PopupMenuItem(value: 'delete', child: Text("Delete Group"))]
    )

          else if (isMember) // Members ko Leave dikhao
            PopupMenuButton(
                onSelected: (v) => _confirmLeaveDialog(context),
                itemBuilder: (context) => [const PopupMenuItem(value: 'leave', child: Text("Leave Group"))]
            ),
        ],
      ),
      //AppBar(title: Text(widget.group['name'])),

      floatingActionButton: isOwner ? FloatingActionButton(
        onPressed: () => _showAddPropertySheet(context),
        backgroundColor: const Color(0xFF1B5E20),
        // --- PERFECT CIRCLE SHAPE ---
        shape: const CircleBorder(),
        // --- ELEVATION (Shadow ke liye) ---
        elevation: 8,
        child: const Icon(
          Icons.add,
          color: Colors.white,
          size: 30, // Thoda bada icon pro lagta hai
        ),
      ) : null,
      body:isMember ? _buildPropertyList() : _buildJoinView()//_buildPropertyList(),
    );
  }

  Widget _buildPropertyList() {
 return Consumer<PropertyProvider>(
   builder: (context, provider, child) {
     if (provider.isLoading && provider.properties.isEmpty) {
       return const Center(child: CircularProgressIndicator(
         valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1B5E20)),


         // Optional: Loader ki thickness badhane ke liye
         strokeWidth: 4.0,
       ));
     }
     if (provider.isLoading && provider.properties.isEmpty) {
       return const Center(
         child: CircularProgressIndicator(
           valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1B5E20)),
           strokeWidth: 4.0,
         ),
       );
     }

     // 2. Agar loading khatam ho chuki hai aur list fir bhi empty hai (NEW)
     if (!provider.isLoading && provider.properties.isEmpty) {
       return Center(
         child: Column(
           mainAxisAlignment: MainAxisAlignment.center,
           children: [
             Icon(Icons.maps_home_work_outlined, size: 80, color: Colors.grey[400]),
             const SizedBox(height: 16),
             const Text(
               "No Properties Found",
               style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey),
             ),

           ],
         ),
       );
     }
     return Column(children:[AppAdBanner(placement:'property_list_inline',token:widget.token),Expanded(child:ListView.builder(
       controller: _scrollController,
       itemCount: provider.properties.length + (provider.isLoading ? 1 : 0),
       itemBuilder: (context, index) {
         if (index == provider.properties.length) return const Center(child: CircularProgressIndicator());

         final property = provider.properties[index];
         return PropertyWidgetElement.buildPropertyPostCard(
           context: context,
           property: property,
           onLike: () {
             Provider.of<PropertyProvider>(context, listen: false)
                 .toggleWishlist(widget.token, property['id']);
           },
           onChat: () => _showPrivateInquiry(context, property),
           onEdit: (selectedProperty) {
             _showEditPropertySheet(context, selectedProperty);
           },
           onViewInquiries:(p) {
             // Yahan aap apni ChatUserList wali screen par bhejenge
             Navigator.push(
               context,
               MaterialPageRoute(builder: (context) => PropertyInquiryListScreen(property: p,token: widget.token)),
             );
           },

           // Naya Delete Function
           onDelete: (selectedProperty) {
             _confirmDeleteDialog(context, selectedProperty);
           },

         );
       },
     ))]);
   },
 );
  }

  Widget _buildJoinView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.group_add_outlined, size: 80, color: Color(0xFF1B5E20)),
            const SizedBox(height: 20),
            Text("Join ${widget.group['name']}", style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            const Text("You need to join this group to see property listings and details.", textAlign: TextAlign.center),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B5E20),
                padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              onPressed: isJoining ? null : _handleJoin,
              child: isJoining
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text("Join Group Now", style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteDialog(BuildContext context, dynamic property) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Delete Property?"),
        content: Text( "Are you sure you want to permanently delete '${property['title']}'?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(context); // Dialog band karein

              // Provider call karein (jo humne deleteProperty banaya tha)
              final prov = Provider.of<PropertyProvider>(context, listen: false);
              bool success = await prov.deleteProperty(property['id'], widget.token);

              if (success) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Deleted Successfully"), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showEditPropertySheet(BuildContext context, dynamic property) {
    // 1. Controllers mein purana data bharo
    final titleCont = TextEditingController(text: property['title']);
    final priceCont = TextEditingController(text: property['price']?.toString() ?? "");
    final descCont = TextEditingController(text: property['description']);
    final addrCont = TextEditingController(text: property['address']);
    final bedCont = TextEditingController(text: property['bedrooms']?.toString() ?? "");
    final bathCont = TextEditingController(text: property['bathrooms']?.toString() ?? "");
    final areaCont = TextEditingController(text: property['area']?.toString() ?? "");
    final pincodeCont = TextEditingController(text: property['pincode']?.toString() ?? "");
    final manualLocalityCont = TextEditingController(text: property['manual_locality_name']);

    // Pre-selected values from API
    String selectedAreaType = property['area_type'] ?? 'Marla';
    String selectedPriceType = property['price_type'] ?? 'Total';
    int? selectedStateId = property['states_id'];
    int? selectedDistrictId = property['districts_id'];
    int? selectedCityId = property['cities_or_talukas_id'];

    List<dynamic> states = [];
    List<dynamic> districts = [];
    List<dynamic> cities = [];
    // API se aayi hui images (String list)
    List<dynamic> existingImages = property['property_images'] is String
        ? jsonDecode(property['property_images']) : List<dynamic>.from(property['property_images'] ?? const []);
    List<XFile> newSelectedImages = []; // Jo user ab select karega

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                left: 20, right: 20, top: 15,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.85),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(10))),
                    const SizedBox(height: 20),
                    const Text("Update Property", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                    const SizedBox(height: 25),

                    _buildGlassField(titleCont, "Title", Icons.title),
                    Row(
                      children: [
                        Expanded(child: _buildGlassField(priceCont, "Price", Icons.payments, isNum: true)),
                        const SizedBox(width: 10),
                        _glassDropdown(
                          value: selectedPriceType,
                          items: ['Total', 'Monthly', 'PKR', 'USD'],
                          onChanged: (v) => setModalState(() => selectedPriceType = v!),
                        ),
                      ],
                    ),

                    _buildGlassField(descCont, "Description", Icons.description, maxLines: 2),

                    // --- LOCATION SECTION ---
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text("Location Details", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                    ),
                    const SizedBox(height: 15),
                  const SizedBox(height: 10),

                  // State FutureBuilder
                  FutureBuilder<List<dynamic>>(
                    future: states.isEmpty ? LocationService.getStates() : Future.value(states),
                    builder: (context, snapshot) {
                      if (snapshot.hasData) states = snapshot.data!;
                      return _locationGlassDropdown<int>(
                        hint: "Select State",
                        value: selectedStateId,
                        items: states.map((e) => DropdownMenuItem<int>(value: e['id'], child: Text(e['name']))).toList(),
                        onChanged: (v) async {
                          setModalState(() {
                            selectedStateId = v;
                            selectedDistrictId = null;
                            districts = [];
                          });
                          var fetched = await LocationService.getDistricts(v!);
                          setModalState(() => districts = fetched);
                        },
                      );
                    },
                  ),
// District (Only show if state selected)
                  if (selectedStateId != null)
                FutureBuilder<List<dynamic>>(
            future: districts.isEmpty ? LocationService.getDistricts(selectedStateId!) : Future.value(districts),
          builder: (context, snapshot) {
            if (snapshot.hasData) districts = snapshot.data!;
            return _locationGlassDropdown<int>(
              hint: "Select District",
              value: selectedDistrictId,
              items: districts.map((e) => DropdownMenuItem<int>(value: e['id'], child: Text(e['name']))).toList(),
              onChanged: (v) async {
                setModalState(() {
                  selectedDistrictId = v;
                  selectedCityId = null;
                  cities = [];
                });
                var fetched = await LocationService.getCities(v!);
                setModalState(() => cities = fetched);
              },
            );
          },
        ),

                    _buildGlassField(manualLocalityCont, "Nagar / Village Name", Icons.holiday_village),
                    _buildGlassField(pincodeCont, "Pincode", Icons.pin_drop, isNum: true),
                    _buildGlassField(addrCont, "Full Address", Icons.location_on),

                    // --- PROPERTY SPECS ---
                    Row(
                      children: [
                        Expanded(child: _buildGlassField(bedCont, "Beds", Icons.bed, isNum: true)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildGlassField(bathCont, "Baths", Icons.bathtub, isNum: true)),
                      ],
                    ),

                    Row(
                      children: [
                        Expanded(child: _buildGlassField(areaCont, "Area Size", Icons.square_foot, isNum: true)),
                        const SizedBox(width: 10),
                        _glassDropdown(
                          value: selectedAreaType,
                          items: ['Marla', 'Kanal', 'Sq.Ft'],
                          onChanged: (v) => setModalState(() => selectedAreaType = v!),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),Row(
                      children: [
                        Expanded(child: _buildGlassField(priceCont, "Price", Icons.payments, isNum: true)),
                        const SizedBox(width: 10),
                        _glassDropdown(
                          value: selectedPriceType,
                          items: ['Total', 'Monthly', 'PKR', 'USD'],
                          onChanged: (v) => setModalState(() => selectedPriceType = v!),
                        ),
                      ],
                    ),

                    _buildGlassField(descCont, "Description", Icons.description, maxLines: 2),

                    // --- LOCATION SECTION ---


                    // State Dropdown


                    _buildGlassField(manualLocalityCont, "Nagar / Village Name", Icons.holiday_village),
                    _buildGlassField(pincodeCont, "Pincode", Icons.pin_drop, isNum: true),
                    _buildGlassField(addrCont, "Full Address", Icons.location_on),



                    const SizedBox(height: 20),
                    // --- IMAGES SECTION (FIXED DELETE) ---
                    const Align(alignment: Alignment.centerLeft, child: Text("Images (Hold to Delete)", style: TextStyle(fontWeight: FontWeight.bold))),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 110,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          GestureDetector(
                            onTap: () async {
                              final List<XFile> images = await ImagePicker().pickMultiImage();
                              if (images.isNotEmpty) setModalState(() => newSelectedImages.addAll(images));
                            },
                            child: _buildAddImagePlaceholder(),
                          ),
                          // Purani Images
                          ...existingImages.map((imgUrl) => _buildExistingImageTile(
                              context,
                              imgUrl,
                              property['id'],
                                  () => setModalState(() => existingImages.remove(imgUrl)) // UI update callback
                          )).toList(),
                          // Nayi Images
                          ...newSelectedImages.map((file) => _buildNewImageTile(
                              file,
                                  () => setModalState(() => newSelectedImages.remove(file)) // UI update callback
                          )).toList(),
                        ],
                      ),
                    ),
                    // --- UPDATE BUTTON ---
                    Consumer<PropertyProvider>(
                      builder: (context, provider, _) => GestureDetector(
                        onTap: provider.isSaving ? null : () async {
                          Map<String, dynamic> updateData = {
                            'title': titleCont.text,
                            'description': descCont.text,
                            'price': priceCont.text,
                            'price_type': selectedPriceType,
                            'address': addrCont.text,
                            'bedrooms': bedCont.text,
                            'bathrooms': bathCont.text,
                            'area': areaCont.text,
                            'area_type': selectedAreaType,
                            'pincode': pincodeCont.text,
                          };

                          // 1. Update Text Data
                          bool textUpdate = await provider.updateInfo(property['id'], widget.token, updateData);

                          // 2. Add New Images if selected
                          if (newSelectedImages.isNotEmpty) {
                           // List<XFile> imageFiles = newSelectedImages.map((x) => File(x.path)).toList();
                            //await provider.uploadImages(property['id'], widget.token, imageFiles);
                            await provider.uploadImages(
                                property['id'],
                                widget.token,
                                newSelectedImages // Ye already List<XFile> hai
                            );
                          }

                          if (textUpdate) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Property Updated!"), backgroundColor: Colors.green));
                          }
                        },
                        child: _buildGlassSubmitButton(provider.isSaving, "Update Changes"),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  Widget _buildAddImagePlaceholder() {
    return Container(
      width: 100,
      height: 100,
      margin: const EdgeInsets.only(right: 12, top: 10, bottom: 10),
      decoration: BoxDecoration(
        // --- GLASS TINT ---
        color: Colors.white.withOpacity(0.4),
        borderRadius: BorderRadius.circular(15),
        // --- DASHED OR SOLID BORDER ---
        border: Border.all(
          color: const Color(0xFF1B5E20).withOpacity(0.5),
          width: 1.5,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Pulsating Effect Icon
          Icon(
            Icons.add_a_photo_rounded,
            color: const Color(0xFF1B5E20),
            size: 32,
          ),
          const SizedBox(height: 8),
          const Text(
            "Add Photos",
            style: TextStyle(
              color: Color(0xFF1B5E20),
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildNewImageTile(XFile file, VoidCallback onRemove) {
    return Stack(
      children: [
        Container(
          width: 100,
          height: 100,
          margin: const EdgeInsets.only(right: 12, top: 10, bottom: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFF1B5E20).withOpacity(0.3), width: 1),
            boxShadow: const [
              BoxShadow(color: Colors.black12, blurRadius: 5, offset: Offset(0, 2))
            ],
            image: DecorationImage(
              // Web aur Mobile dono ke liye safe image loading
              image: kIsWeb
                  ? NetworkImage(file.path)
                  : FileImage(File(file.path)) as ImageProvider,
              fit: BoxFit.cover,
            ),
          ),
        ),
        // --- REMOVE BUTTON (Cross Icon) ---
        Positioned(
          top: 0,
          right: 5,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
              ),
              child: const Icon(
                Icons.close,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        ),
        // --- NEW LABEL (Optional: Pehchanne ke liye ki ye abhi select hui hai) ---
        Positioned(
          bottom: 15,
          left: 5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF1B5E20).withOpacity(0.8),
              borderRadius: BorderRadius.circular(5),
            ),
            child: const Text(
              "NEW",
              style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
  Widget _buildGlassSubmitButton(bool isSaving, String text) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: 55,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        // --- GLASSY GRADIENT ---
        gradient: isSaving
            ? LinearGradient(colors: [Colors.grey.shade400, Colors.grey.shade600])
            : const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF388E3C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        // --- CRYSTAL BORDER ---
        border: Border.all(
          color: Colors.white.withOpacity(0.3),
          width: 1.5,
        ),
        // --- GLOW SHADOW ---
        boxShadow: [
          if (!isSaving)
            BoxShadow(
              color: const Color(0xFF1B5E20).withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            )
        ],
      ),
      child: Center(
        child: isSaving
            ? const SizedBox(
          height: 24,
          width: 24,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 3,
          ),
        )
            : Text(
          text.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            shadows: [
              Shadow(color: Colors.black26, blurRadius: 2, offset: Offset(1, 1))
            ],
          ),
        ),
      ),
    );
  }
  // --- HELPER: Existing Image Tile with Delete Logic ---
  Widget _buildExistingImageTile(BuildContext context, String url, int id, VoidCallback onDeleteLocal) {
    return GestureDetector(
      onLongPress: () async {
        // Confirmation Dialog call karein (optional)
        bool? confirm = await _showDeleteConfirmImage(context);
        if(confirm == true) {
          final provider = Provider.of<PropertyProvider>(context, listen: false);
          bool ok = await provider.deleteImage(id, widget.token, url);
          if(ok) onDeleteLocal();
        }
      },
      child: Container(
        width: 80, margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          image: DecorationImage(image: NetworkImage(Uri.tryParse(url.toString())?.hasAbsolutePath == true ? url.toString() : "${ApiUrls.domainbaseUrl}/$url"), fit: BoxFit.cover),
        ),
        child: const Align(alignment: Alignment.topRight, child: Icon(Icons.remove_circle, color: Colors.red, size: 20)),
      ),
    );
  }

  Future<bool?> _showDeleteConfirmImage(BuildContext context) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8), // Background blur karega
        child: AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.9), // Glass tint
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.red),
              SizedBox(width: 10),
              Text("Delete Image?", style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          content: const Text(
            "Kya aap sach mein ye photo delete karna chahte hain? Ye action wapas nahi liya ja sakta.",
            style: TextStyle(fontSize: 14),
          ),
          actions: [
            // CANCEL BUTTON
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("CANCEL", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
            ),
            // DELETE BUTTON (Premium Look)
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text("DELETE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
  void _showPrivateInquiry(BuildContext context, dynamic property) {
    final TextEditingController _messageController = TextEditingController();
    final ScrollController _chatScrollController = ScrollController();
    bool isSending = false;
    final AudioRecorder _audioRecorder = AudioRecorder(); // Audio record karne ke liye
    bool isRecording = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          // Screen ki 75% height lega taaki chat list ke liye jagah bane
          height: MediaQuery.of(context).size.height * 0.75,
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            children: [
              // --- HEADER ---
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.chat_bubble_outline, color: Color(0xFF1B5E20)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Inquiry: ${property['title']}",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                  ],
                ),
              ),
              const Divider(height: 1),

              // --- 1. CHAT LIST SECTION (Chips ke upar) ---
              Expanded(
                child: FutureBuilder<List<dynamic>>(
                  future: PropertyChatService().getHistory(widget.token, property['id'], property['user_id']),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final messages = snapshot.data ?? [];
                    if (messages.isEmpty) {
                      return const Center(child: Text("No messages yet. Ask the owner!"));
                    }
                    return ListView.builder(
                      controller: _chatScrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        // Note: sender_id ko apni current auth user id se compare karein
                        // yahan logic check karein ke isMe true kab hoga
                        print("myid ${myId.toString()}// sender_id:${msg['sender_id']} / creater Id:${widget.group['creator_id']}");
                         bool isMe = msg['sender_id'].toString() ==myId.toString(); //widget.group['creator_id'].toString();
                        return PropertyWidgetElement.buildChatBubble(msg['message'], isMe);//  _buildChatBubble(msg['message'], isMe);
                      },
                    );
                  },
                ),
              ),

              // --- 2. QUICK SUGGESTION CHIPS ---
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                color: Colors.grey[50],
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Row(
                    children: ["Is it available?", "Final Price?", "I'm interested!"].map((msg) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(msg, style: const TextStyle(fontSize: 12)),
                        onPressed: () {
                          _messageController.text = msg;
                        },
                      ),
                    )).toList(),
                  ),
                ),
              ),

              // --- 3. MESSAGE INPUT BOX ---
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 5, 15, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        decoration: InputDecoration(
                          hintText: "Type your message...",
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: isSending ? null : () async {
                        if (_messageController.text.isEmpty) return;

                        setModalState(() => isSending = true);
                        bool success = await PropertyChatService().sendPropertyMessage(
                          token: widget.token,
                          receiverId: property['user_id'],
                          propertyId: property['id'],
                          message: _messageController.text,
                        );

                        if (success) {
                          _messageController.clear();
                          // Chat refresh karne ke liye state update karein
                          setModalState(() {
                            isSending = false;
                          });
                          // Optional: _scrollToBottom call karein
                        } else {
                          setModalState(() => isSending = false);
                        }
                      },
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: isSending ? Colors.grey : const Color(0xFF25D366),
                        child: isSending
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.send, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddPropertySheet(BuildContext context) {
    // Controllers (Same as before)
    List<XFile> selectedImages = [];
    final titleCont = TextEditingController();
    final priceCont = TextEditingController();
    final descCont = TextEditingController();
    final addrCont = TextEditingController();
    final bedCont = TextEditingController();
    final bathCont = TextEditingController();
    final areaCont = TextEditingController();
    final pincodeCont=TextEditingController();
    String selectedAreaType = 'Marla';
    String selectedPriceType = 'Total';
    int? selectedStateId;
    int? selectedDistrictId;
    //int? selectedCityId;

    double? selectedLat;
    double? selectedLng;
    List<dynamic> states = [];
    List<dynamic> districts = [];
    List<dynamic> cities = [];
    List<dynamic> localities = [];
    String? pickedAddress;
    String? pincode;
    final manualLocalityCont = TextEditingController();

  final provider= Provider.of<PropertyProvider>(context, listen: false);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent, // Background transparent rakhna hai
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), // High-quality blur
            child: Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                left: 20, right: 20, top: 15,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.8), // Glass tint
                borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Handle bar
                    Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(10))),
                    const SizedBox(height: 20),
                    const Text("Create Property Post", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                    const SizedBox(height: 25),

                    _buildGlassField(titleCont, "Title", Icons.title),

                    Row(
                      children: [
                        Expanded(child: _buildGlassField(priceCont, "Price", Icons.payments, isNum: true)),
                        const SizedBox(width: 10),
                        _glassDropdown(
                          value: selectedPriceType,
                          items: ['Total', 'Monthly', 'PKR', 'USD'],
                          onChanged: (v) => setModalState(() => selectedPriceType = v!),
                        ),
                      ],
                    ),

                    _buildGlassField(descCont, "Description", Icons.description, maxLines: 2),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text("Location Details",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))
                      ),
                    ),
                    const SizedBox(height: 15),
                    FutureBuilder<List<dynamic>>(
                      future: states.isEmpty ? LocationService.getStates() : Future.value(states),
                      builder: (context, snapshot) {
                        if (snapshot.hasData && states.isEmpty) states = snapshot.data!;
                        return _locationGlassDropdown<int>(
                          hint: "Select State",
                          value: selectedStateId,
                          items: states.map((e) => DropdownMenuItem<int>(value: e['id'], child: Text(e['name']))).toList(),
                          onChanged: (v) async {
                            setModalState(() {
                              selectedStateId = v;
                              selectedDistrictId = null; // Reset niche wale dropdowns
                              districts = [];
                            });
                            var fetched = await LocationService.getDistricts(v!);
                            setModalState(() => districts = fetched);
                          },
                        );
                      },
                    ),

// 2. District Dropdown (Only show if state is selected)
                    if (selectedStateId != null)
                      _locationGlassDropdown<int>(
                        hint: "Select District",
                        value: selectedDistrictId,
                        items: districts.map((e) => DropdownMenuItem<int>(value: e['id'], child: Text(e['name']))).toList(),
                        onChanged: (v) async {
                          setModalState(() {
                            selectedDistrictId = v;
                            selectedCityId = null;
                            cities = [];
                          });
                          var fetched = await LocationService.getCities(v!);
                          setModalState(() => cities = fetched);
                        },
                      ),

// 3. City/Taluka Dropdown
                    /*if (selectedDistrictId != null)
                      _locationGlassDropdown<int>(
                        hint: "Select City/Taluka",
                        value: selectedCityId,
                        items: cities.map((e) => DropdownMenuItem<int>(value: e['id'], child: Text(e['name']))).toList(),
                        onChanged: (v) => setModalState(() => selectedCityId = v),
                      ),*/
                    if (selectedDistrictId != null)
                      GestureDetector(
                        onTap: () => _showLiveSearchSheet(selectedDistrictId!, setModalState),
                        child: _buildGlassFieldDisplay(
                            SelectCityName ?? "Select City/Taluka",
                            Icons.location_city
                        ),
                      ),

// 4. Manual Locality / Village Input
// Jab City select ho jaye, tab user ko nagar/gaon dalne do
                    if (selectedCityId != null)
                      _buildGlassField(manualLocalityCont, "Nagar / Village Name", Icons.holiday_village),
                    const SizedBox(height: 25),
                    if (selectedCityId != null)
                    _buildGlassField(pincodeCont, "Pincode", Icons.title),

// --- PASTE MAP PICKER SECTION HERE ---
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.4),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.white.withOpacity(0.5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.my_location, color: Color(0xFF1B5E20), size: 20),
                                const SizedBox(width: 10),
                            Expanded(
                                child:
                                Text(
                                  // Yahan agar address hai toh wo dikhega, warna default text

                                  pickedAddress ?? "Pin on Map (Optional)",
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: pickedAddress != null ? Colors.green.shade800 : Colors.black54,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600),
                                )),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () async {
                            // --- PRO TIP: Yahan City/District ka naam pass karein ---
                            String cityName = cities.firstWhere((e) => e['id'] == selectedCityId, orElse: () => {'name': ''})['name'];
// 1. Dropdown se names nikal lo (OrElse zaroori hai crash se bachne ke liye)
                            String sName = states.firstWhere((e) => e['id'] == selectedStateId, orElse: () => {'name': ''})['name'];
                            String dName = districts.firstWhere((e) => e['id'] == selectedDistrictId, orElse: () => {'name': ''})['name'];
                            String cName = cities.firstWhere((e) => e['id'] == selectedCityId, orElse: () => {'name': ''})['name'];

                            // 2. Manual fields se data lo
                            String locality = manualLocalityCont.text.trim();
                            String pincode = pincodeCont.text.trim();

                            // 3. Ek solid Search Query banao (Sequence: Locality -> Pincode -> City -> State -> India)
                            // Hum empty fields ko filter kar denge taaki extra comma na aaye
                            List<String> addressParts = [
                              if (locality.isNotEmpty) locality,
                              if (pincode.isNotEmpty) pincode,
                              if (cName.isNotEmpty) cName,
                              if (dName.isNotEmpty && dName != cName) dName, // Duplicate check
                              if (sName.isNotEmpty) sName,
                              "India"
                            ];

                            String finalSearchQuery = addressParts.join(", ");

                            print("Bhej rahe hain: $finalSearchQuery");
                            final mresult = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => PropertyMapPicker(initialSearchQuery: finalSearchQuery,address: addrCont.text,),
                              ),
                            );
print("mresult data");
                            if (mresult != null) {
                              final LatLng result=mresult["latlng"];

                              String address = await getAddressFromLatLng(result.latitude, result.longitude);

                              setModalState(() {
                                selectedLat = result.latitude;
                                selectedLng = result.longitude;
                                addrCont.text=mresult['address'];
                                pickedAddress = address;

                              });
                            }
                          },
                          child: Container(
                            height: 50,
                            width: 50,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF1B5E20), Color(0xFF388E3C)]),
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: [BoxShadow(color: const Color(0xFF1B5E20).withOpacity(0.3), blurRadius: 8)],
                            ),
                            child: const Icon(Icons.map, color: Colors.white),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    _buildGlassField(addrCont, "Address", Icons.location_on),

                    Row(
                      children: [
                        Expanded(child: _buildGlassField(bedCont, "Beds", Icons.bed, isNum: true)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildGlassField(bathCont, "Baths", Icons.bathtub, isNum: true)),
                      ],
                    ),

                    Row(
                      children: [
                        Expanded(child: _buildGlassField(areaCont, "Area Size", Icons.square_foot, isNum: true)),
                        const SizedBox(width: 10),
                        _glassDropdown(
                          value: selectedAreaType,
                          items: ['Marla', 'Kanal', 'Sq.Ft'],
                          onChanged: (v) => setModalState(() => selectedAreaType = v!),
                        ),
                      ],
                    ),

                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text("Property Images",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))
                      ),
                    ),
                    const SizedBox(height: 10),

                    SizedBox(
                      height: 120, // Preview height
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          // Add Button
                          GestureDetector(
                            onTap: () async {
                              final ImagePicker picker = ImagePicker();
                              final List<XFile> images = await picker.pickMultiImage();
                              if (images.isNotEmpty) {
                                setModalState(() {
                                  selectedImages.addAll(images);//images.map((e) => File(e.path)));
                                });
                              }
                            },
                            child: Container(
                              width: 100,
                              margin: const EdgeInsets.only(right: 10, bottom: 10, top: 10),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.4),
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: Colors.white.withOpacity(0.5)),
                              ),
                              child: const Icon(Icons.add_a_photo_outlined, color: Color(0xFF1B5E20), size: 30),
                            ),
                          ),

                          // Images Preview List
                          ...selectedImages.asMap().entries.map((entry) {
                            int index = entry.key;
                            XFile file = entry.value;

                            return Stack(
                              children: [
                                Container(
                                  width: 100,
                                  height: 100,
                                  margin: const EdgeInsets.only(right: 12, top: 10),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(15),
                                    image: DecorationImage(image: //FileImage(file)
                                    kIsWeb
                                        ? NetworkImage(file.path) // Web par XFile ka path ek blob URL hota hai
                                        : FileImage(File(file.path))
                                        , fit: BoxFit.cover),
                                    boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)],
                                  ),
                                ),
                                // REMOVE BUTTON (Cross Icon)
                                Positioned(
                                  top: 0,
                                  right: 5,
                                  child: GestureDetector(
                                    onTap: () {
                                      setModalState(() {
                                        selectedImages.removeAt(index);
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.close, size: 16, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    // --- YEH RAHA AAPKA SAVE BUTTON (NEW & GLOSSY) ---
                    GestureDetector(
                      onTap:provider.isSaving
                          ? null
                          :  () async {
                        if (titleCont.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Title missing!")));
                          return;
                        }

                        final Map<String, dynamic> data = {
                          'spotthreesixtygroup_id': widget.group['id'],
                          'title': titleCont.text,
                          'description': descCont.text,
                          'price': priceCont.text,
                          'price_type': selectedPriceType,
                          'address': addrCont.text,
                          'bedrooms': bedCont.text,
                          'bathrooms': bathCont.text,
                          'area': areaCont.text,
                          'area_type': selectedAreaType,
                          'state_id': selectedStateId,
                          'district_id': selectedDistrictId,
                          'city_id': selectedCityId,
                          'locality_name': manualLocalityCont.text, // Nagar/Village
                          'pincode': pincodeCont.text, // Controller se uthaya
                          'is_mobile': 1,

                        };

                        final provider = Provider.of<PropertyProvider>(context, listen: false);
                        bool success = await provider.addProperty(data,selectedImages, widget.token);

                        if (success) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Property Saved!")));
                        }
                      },
                      child:
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 55,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: provider.isSaving
                              ? LinearGradient(colors: [Colors.grey.shade400, Colors.grey.shade600])
                              : const LinearGradient(colors: [Color(0xFF1B5E20), Color(0xFF388E3C)]),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            if (!provider.isSaving)
                              BoxShadow(
                                color: const Color(0xFF1B5E20).withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              )
                          ],
                        ),
                        child: Center(
                          // --- LOADER LOGIC ---
                          child: provider.isSaving
                              ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                              : const Text(
                            "Post Property Nows ",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassFieldDisplay(String text, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.4),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF1B5E20), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: text.contains("Select") ? Colors.black54 : Colors.black87,
                fontWeight: text.contains("Select") ? FontWeight.normal : FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Icon(Icons.arrow_drop_down, color: Colors.black54),
        ],
      ),
    );
  }

  void _showLiveSearchSheet(int districtId, StateSetter setModalState) {
    List<dynamic> liveCities = [];
    bool isLoading = false;
    Timer? _debounce; // Server bachane ke liye (Debounce)

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          height: MediaQuery.of(context).size.height * 0.7,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text("Search City/Taluka", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
              const SizedBox(height: 15),
              TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: "Type city name (e.g. Amravati)",
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: isLoading ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)) : null,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                ),
                onChanged: (value) {
                  // Debouncing: User ke rukne ka wait karo (500ms)
                  if (_debounce?.isActive ?? false) _debounce!.cancel();
                  _debounce = Timer(const Duration(milliseconds: 500), () async {
                    if (value.length < 2) return;

                    setSheetState(() => isLoading = true);
                    var results = await LocationService.getCitiesSearch(districtId, searchQuery: value);
                    setSheetState(() {
                      liveCities = results;
                      isLoading = false;
                    });
                  });
                },
              ),
              const SizedBox(height: 15),
              Expanded(
                child: liveCities.isEmpty && !isLoading
                    ? const Center(child: Text("No cities found. Try typing..."))
                    : ListView.builder(
                  itemCount: liveCities.length,
                  itemBuilder: (context, index) {
                    return ListTile(
                      title: Text(liveCities[index]['name']),
                      onTap: () {
                        print("live cities ${liveCities}");
                        setModalState(() {
                          selectedCityId = liveCities[index]['id'];
                          SelectCityName = liveCities[index]['name'];
                        });
                        print("live cities ${SelectCityName}");

                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSearchDialog(String title, List<dynamic> items, Function(int?) onSelect) {
    TextEditingController _filter = TextEditingController();
    List<dynamic> filteredItems = List.from(items);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(title, style: const TextStyle(color: Color(0xFF1B5E20))),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // SEARCH FIELD
                TextField(
                  controller: _filter,
                  decoration: InputDecoration(
                    hintText: "Search here...",
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onChanged: (v) {
                    setDialogState(() {
                      filteredItems = items
                          .where((e) => e['name'].toString().toLowerCase().contains(v.toLowerCase()))
                          .toList();
                    });
                  },
                ),
                const SizedBox(height: 10),
                // LIST
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: filteredItems.length,
                    itemBuilder: (context, index) {
                      return ListTile(
                        title: Text(filteredItems[index]['name']),
                        onTap: () {
                          onSelect(filteredItems[index]['id']);
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _searchableLocationDropdown({
    required String hint,
    required int? value,
    required List<dynamic> items,
    required Function(int?) onChanged,
  })
  {
    // Current selected name nikalne ke liye
    String selectedName = items.firstWhere(
            (e) => e['id'] == value,
        orElse: () => {'name': hint}
    )['name'];

    return GestureDetector(
      onTap: () {
        // Searchable Dialog khulega
        _showSearchDialog(hint, items, onChanged);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.4),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              selectedName,
              style: TextStyle(
                color: value != null ? Colors.black87 : Colors.black54,
                fontWeight: value != null ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            const Icon(Icons.search, color: Color(0xFF1B5E20), size: 20),
          ],
        ),
      ),
    );
  }
  Future<String> getAddressFromLatLng(double lat, double lng) async {
    try {
      // Nominatim (OpenStreetMap) ka free reverse geocoding
      final url = Uri.parse('https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1');
      final response = await http.get(url, headers: {'User-Agent': 'com.spot365.app'});

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // 'display_name' mein pura address hota hai
        return data['display_name'] ?? "Location Picked";
      }
    } catch (e) {
      print("Address Error: $e");
    }
    return "Location Picked";
  }
  Widget _locationGlassDropdown<T>({
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required Function(T?) onChanged,
    String hint = "Select Location",
  })
  {
    return Container(
      margin: const EdgeInsets.only(bottom: 15), // Har dropdown ke beech gap
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.4),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(0.5), width: 1),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true, // Dropdown ko box ke barabar stretch karega
          hint: Text(hint, style: TextStyle(color: Colors.grey.shade700, fontSize: 14)),
          icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF1B5E20)),
          dropdownColor: Colors.white.withOpacity(0.9), // Glassy menu background
          borderRadius: BorderRadius.circular(15),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

// Glassy Input Field
  Widget _buildGlassField(TextEditingController controller, String label, IconData icon, {bool isNum = false, int maxLines = 1}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.4),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(0.5)),
      ),
      child: TextField(
        controller: controller,
        keyboardType: isNum ? TextInputType.number : TextInputType.text,
        maxLines: maxLines,
        style: const TextStyle(fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: Colors.black54, fontSize: 14),
          prefixIcon: Icon(icon, color: const Color(0xFF1B5E20), size: 22),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        ),
      ),
    );
  }

// Glassy Dropdown
  Widget _glassDropdown({required String value, required List<String> items, required Function(String?) onChanged}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.4),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(0.5)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF1B5E20)),
          items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontWeight: FontWeight.w600)))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
// 4. Input Field Design Helper
  Widget _buildField(TextEditingController controller, String label, IconData icon, {bool isNum = false, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: isNum ? TextInputType.number : TextInputType.text,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF1B5E20), size: 20),
          filled: true,
          fillColor: Colors.grey[100],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        ),
      ),
    );
  }
}
