import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spot365/services/property_service.dart';

class GroupProvider with ChangeNotifier {
  final PropertyService _service = PropertyService();

  List<dynamic> _groups = [];
  bool _isLoading = false;
  int _currentPage = 1;
  int _lastPage = 1;
  String _currentSearchQuery = "";
  Timer? _debounce;
  // Search specific variables

  List<dynamic> get groups => _groups;
  bool get isLoading => _isLoading;

  Future<void> initGroups(String token) async {
    _currentPage = 1;
    _groups = [];
    await loadMoreGroups(token);
  }
  Future<void> vloadMoreGroups(String token) async {
    if (_isLoading || (_currentPage > _lastPage && _currentPage != 1)) return;

    _isLoading = true;
    notifyListeners();

    final result = await _service.fetchGlobalGroups(token,query :_currentSearchQuery, page:_currentPage);

    //final result = await _service.fetchMyGroups(token, page: _currentPage);




    if (result['data'].isNotEmpty) {
      _groups.addAll(result['data']); // Naya data purane mein merge karein
      _lastPage = result['last_page'];
      _currentPage++;
    }

    _isLoading = false;
    notifyListeners();
  }
  // Load More logic for 20k+ users performance
  Future<void> refreshGroups(String token) async {
    _currentPage = 1; // Reset to page 1
    _groups = [];    // Clear existing list
    // loadMoreGroups ko call karne ke bajaye directly fetch karein
    _isLoading = true;
    notifyListeners();

    final result = await _service.fetchMyGroups(token, page: _currentPage);

    if (result['data'].isNotEmpty) {
      _groups.addAll(result['data']); // Naya data purane mein merge karein
      _lastPage = result['last_page'];
      _currentPage++;
    }

    _isLoading = false;
    notifyListeners();

  }
  Future<void> loadMoreGroups(String token) async {
    if (_isLoading || (_currentPage > _lastPage && _currentPage != 1)) return;

    _isLoading = true;
    notifyListeners();

    final result = await _service.fetchMyGroups(token, page: _currentPage);

    if (result['data'].isNotEmpty) {
      _groups.addAll(result['data']); // Naya data purane mein merge karein
      _lastPage = result['last_page'];
      _currentPage++;
    }

    _isLoading = false;
    notifyListeners();
  }
  // Group Create karne ke liye
  Future<void> createNewGroup(String name, String token, BuildContext context,XFile? imageFile) async {
    _isLoading = true;
    notifyListeners();

    final result = await _service.creategroup(name, token,imageFile);

    if (result is Map && result['success'] == true && result['data'] is Map) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Group created'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      // Create hote hi dobara list fetch karein taaki naya group dikh jaye
      await refreshGroups(token);
      notifyListeners();

      if (context.mounted) Navigator.pop(context, <String,dynamic>{...Map<String,dynamic>.from(result['data'] as Map), 'is_my_group': 1, 'membership_status': 'approved', 'members_count': 1});
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to create group")),
      );
    }

    _isLoading = false;
    notifyListeners();
  }

  // --- Search Handle Function ---
  void onSearchChanged(String query, String token) {
    _currentSearchQuery = query;

    if (_debounce?.isActive ?? false) _debounce!.cancel();

    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (query.isEmpty) {
        initGroups(token); // Wapis My Groups par le jao
      } else {
        _startNewSearch(token);

      }
    });
  }

  Future<void> _startNewSearch(String token) async {
    _currentPage = 1;
    _groups = [];
    _lastPage = 1;
    await vloadMoreGroups(token);
  }
}