import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/property_service.dart';

class PropertyProvider with ChangeNotifier {
  final PropertyService _service = PropertyService();
  List<dynamic> _wishlistProperties = [];
  List<dynamic> get wishlistProperties => _wishlistProperties;
  List<dynamic> _properties = [];
  Map<String, dynamic>? _currentProperty;
  Map<String, dynamic>? get currentProperty => _currentProperty;

  bool _isLoading = false;
  int _currentPage = 1;
  int _lastPage = 1;
  bool _isSaving = false;
  bool get isSaving => _isSaving;
  List<dynamic> get properties => _properties;
  bool get isLoading => _isLoading;

  bool _isDeleting = false;
  bool get isDeleting => _isDeleting;

  // 1. Fetch Property Detail
  Future<void> fetchProperty(int id, String token) async {
    _isLoading = true;
    notifyListeners();

    _currentProperty = await _service.getPropertyDetail(id, token);

    _isLoading = false;
    notifyListeners();
  }

  // 2. Update Property Info (Text Data)
  Future<bool> updateInfo(int id, String token, Map<String, dynamic> data) async {
    _isSaving = true;
    notifyListeners();

    bool success = await _service.updateProperty(id, token, data);

    if (success) {
      // Local data update kar do taaki turant refresh na karna pade
      _currentProperty?.addAll(data);
    }

    _isSaving = false;
    notifyListeners();
    return success;
  }

  // 3. Upload New Images
  Future<bool> uploadImages(int id, String token, List<XFile> images) async {
    _isSaving = true;
    notifyListeners();

    bool success = await _service.addPropertyImages(id, token, images);

    if (success) {
      // Upload ke baad naya data fetch kar lo taaki nayi images dikhne lagein
      await fetchProperty(id, token);
    }

    _isSaving = false;
    notifyListeners();
    return success;
  }

  // 4. Delete Specific Image
  Future<bool> deleteImage(int id, String token, String imageUrl) async {
    // Isme saving spinner nahi dikhayenge, direct handle karenge
    bool success = await _service.removePropertyImage(id, token, imageUrl);

    if (success && _currentProperty != null) {
      // Local state se image URL hatao
      List<dynamic> images = _currentProperty!['property_images'] is String
          ? jsonDecode(_currentProperty!['property_images'])
          : _currentProperty!['property_images'];

      images.remove(imageUrl);
      _currentProperty!['property_images'] = images;
      notifyListeners();
    }

    return success;
  }

  // Sirf remove karne ka dedicated function
  Future<void> removeFromWishlist(String token, int propertyId) async {
    // 1. Wishlist list mein index dhoondo
    int index = _wishlistProperties.indexWhere((p) => p['id'] == propertyId);

    if (index != -1) {
      // 2. Backup rakhein agar API fail ho jaye
      var backupProperty = _wishlistProperties[index];

      // 3. OPTIMISTIC UPDATE: Turant list se hatao (UI se gayab ho jayega)
      _wishlistProperties.removeAt(index);
      notifyListeners();

      try {
        // 4. API Call (Backend se remove karne ke liye)
        final result = await _service.toggleWishlist(token, propertyId);

        if (!result['success']) {
          // Agar API fail hui toh wapas add kar do
          _wishlistProperties.insert(index, backupProperty);
          notifyListeners();
          print("API Error: Wishlist item rollback kiya gaya");
        }
      } catch (e) {
        // Network error par rollback
        _wishlistProperties.insert(index, backupProperty);
        notifyListeners();
        print("Provider Error: $e");
      }
    }
  }

  Future<void> fetchMyWishlist(String token) async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _service.getMyWishlist(token);
      print("result data ${result} ");
      if (result['status'] == 'success') {
        _wishlistProperties = result['data']['data'];
      }
    } catch (e) {
      print("Wishlist fetch error: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Data reset aur pehla page load karne ke liye
  Future<void> initProperties(String token, int groupId) async {
    _currentPage = 1;
    _properties = [];
    _isLoading = true;
    notifyListeners();
    await fetchProperties(token, groupId);
  }

  Future<bool> deleteProperty(int id, String token) async {
    _isDeleting = true;
    notifyListeners();

    bool success = await _service.deleteProperty(id, token);

    if (success) {
      // LOCAL UPDATE: Puri list fetch karne ki zaroorat nahi
      _properties.removeWhere((item) => item['id'] == id);
      _isDeleting = false;
      notifyListeners();
      return true;
    }

    _isDeleting = false;
    notifyListeners();
    return false;
  }

  // Properties fetch karne ka main logic
  Future<void> fetchProperties(String token, int groupId) async {
    if (_currentPage > _lastPage && _currentPage != 1) return;

    _isLoading = true;
    notifyListeners();

    try {
      final result = await _service.getProperties(token, groupId, page: _currentPage);

      if (result['data'] != null) {
        _properties.addAll(result['data']);
        _lastPage = result['last_page'] ?? 1;
        _currentPage++;
      }
    } catch (e) {
      print("Provider Error: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Nayi property add hone par list ko local update karna (Performance ke liye)
  /*void addPropertyLocally(dynamic newProperty) {
    _properties.insert(0, newProperty);
    notifyListeners();
  }*/
  Future<bool> addProperty(Map<String, dynamic> data,List<XFile> images, String token) async {
    _isSaving = true; // Loader chalu
    notifyListeners();
print("save");
    try {
      bool success = await _service.storeProperty(data,images, token);

      if (success) {
        // Naya data aane ke baad puri list refresh karo
        await initProperties(token, data['spotthreesixtygroup_id']);
        return true;
      }
      return false;
    } catch (e) {
      print("Insert Error: $e");
      return false;
    } finally {
      _isSaving = false; // Loader band
      notifyListeners();
    }
  }

  // --- FETCH LOGIC ---
  Future<void> toggleWishlist(String token, int propertyId) async {
    // 1. Pehle local list mein property dhoondo
    int index = _properties.indexWhere((p) => p['id'] == propertyId);
    if (index == -1) return;

    // 2. Current state save karo (Error recovery ke liye)
   // bool previousStatus = _properties[index]['is_liked'] ?? false;
    var currentLikeValue = _properties[index]['is_liked'];
    bool isCurrentlyLiked = !(currentLikeValue == 1 || currentLikeValue == true);
    print("cuureent liked ${isCurrentlyLiked}");
    // 3. OPTIMISTIC UPDATE: API ka wait kiye bagair UI badal do
    _properties[index]['is_liked'] = isCurrentlyLiked ? 0 : 1;
    notifyListeners();

    try {
      // 4. API Call
      final result = await _service.toggleWishlist(token, propertyId);

      if (!result['success']) {
        // Agar API fail ho jaye, toh wapas purani state par le aao
        _properties[index]['is_liked'] = isCurrentlyLiked ? 1 : 0;
        notifyListeners();
        print("Wishlist API Error: ${result['message']}");
      } else {
        // Agar success ho, toh server ka exact status set kardo (liked/unliked)
        _properties[index]['is_liked'] = isCurrentlyLiked ? 1 : 0;
        notifyListeners();
      }
    } catch (e) {
      // Catch error: State rollback
      _properties[index]['is_liked'] = isCurrentlyLiked ? 1 : 0;
      notifyListeners();
      print("Provider Wishlist Error: $e");
    }
  }
}