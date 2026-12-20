import 'package:flutter/material.dart';
import 'dart:async';

import 'package:spot365/services/property_service.dart';

class GroupSearcProvider with ChangeNotifier {
  List<dynamic> _groups = [];
  bool _isLoading = false;
  bool _isLoadMore = false;
  int _currentPage = 1;
  int _lastPage = 1;
  String _currentQuery = "";
  String? _token;
  Timer? _debounce;

  // Getters
  List<dynamic> get groups => _groups;
  bool get isLoading => _isLoading;
  bool get isLoadMore => _isLoadMore;
  bool get hasMoreData => _currentPage < _lastPage;

  // --- 1. INITIAL SEARCH / FETCH ---
  Future<void> searchGroups(String query, token, {bool isRefresh = true}) async {
    _token = token?.toString();
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    // Debounce lagaya hai taaki har keypress par API hit na ho
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      if (isRefresh) {
        _isLoading = true;
        _currentPage = 1;
        _groups = [];
        notifyListeners();
      }

      _currentQuery = query;
      final response = await PropertyService.searchGroups(query: query,token:token, page: _currentPage);
    print("vvvv${response}");
      if (response != null) {
        _groups = response['groups'];
        _currentPage = response['current_page'];
        _lastPage = response['last_page'];
      }

      _isLoading = false;
      notifyListeners();
    });
  }

  // --- 2. LOAD MORE (Pagination Logic) ---
  Future<void> loadMore() async {
    // Agar pehle se load ho raha hai ya data khatam ho gaya hai toh rukk jao
    if (_isLoadMore || _currentPage >= _lastPage) return;

    _isLoadMore = true;
    notifyListeners();

    _currentPage++;
    final response = await PropertyService.searchGroups(query: _currentQuery, token: _token, page: _currentPage);

    if (response != null) {
      // Naya data purani list mein add karo
      _groups.addAll(response['groups']);
      _currentPage = response['current_page'];
    }

    _isLoadMore = false;
    notifyListeners();
  }

  // Clean up
  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}