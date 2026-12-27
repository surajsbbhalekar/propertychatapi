import 'package:flutter/foundation.dart';
import 'package:spot365/services/property_service.dart';

typedef DiscoveryLoader = Future<Map<String, dynamic>> Function({
  required String token, required String query, String? cursor,
});

/// Keeps a single bounded page of results. Older search responses may never
/// overwrite a newer query, even if the server returns them out of order.
class GroupSearcProvider with ChangeNotifier {
  GroupSearcProvider({
    DiscoveryLoader? loader,
    this.debounceDuration = const Duration(milliseconds: 400),
  }) : _loader = loader ?? PropertyService.discoverGroups;

  static const int pageSize = 20;
  final DiscoveryLoader _loader;
  final Duration debounceDuration;
  List<Map<String, dynamic>> _groups = const [];
  String _query = '';
  String? _token, _cursor, _next, _previous, _failedCursor;
  String? _error;
  int _page = 1, _failedPage = 1, _generation = 0;
  bool _loading = false, _disposed = false;

  List<Map<String, dynamic>> get groups => _groups;
  String get query => _query;
  String? get error => _error;
  bool get isLoading => _loading;
  bool get hasMoreData => _next != null;
  bool get hasPrevious => _previous != null;
  int get pageNumber => _page;
  bool get canSearch => _query.runes.length >= 2 && (_token?.isNotEmpty ?? false);

  Future<void> searchGroups(String query, String? token) async {
    final version = ++_generation;
    _query = query.trim();
    _token = token;
    _groups = const [];
    _cursor = _next = _previous = _failedCursor = null;
    _page = _failedPage = 1;
    _error = null;
    _loading = canSearch;
    notifyListeners();
    if (!canSearch) return;
    await Future<void>.delayed(debounceDuration);
    if (!_isCurrent(version)) return;
    await _fetch(version, null, 1);
  }

  bool _isCurrent(int version) => !_disposed && version == _generation;

  Future<void> _fetch(int version, String? cursor, int page) async {
    if (!_isCurrent(version) || !canSearch) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _loader(token: _token!, query: _query, cursor: cursor);
      if (!_isCurrent(version)) return;
      final seen = <String>{};
      final data = response['data'] as List;
      _groups = List.unmodifiable(data.whereType<Map>().where((row) =>
        row['id'] != null && seen.add(row['id'].toString()))
        .take(pageSize).map((row) => Map<String, dynamic>.from(row)));
      _cursor = cursor;
      _next = response['next_cursor']?.toString();
      _previous = response['previous_cursor']?.toString();
      _page = page;
    } catch (e) {
      if (!_isCurrent(version)) return;
      _error = e.toString().replaceFirst('Exception: ', '');
      _failedCursor = cursor;
      _failedPage = page;
    } finally {
      if (_isCurrent(version)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (_loading || _next == null) return;
    await _fetch(++_generation, _next, _page + 1);
  }
  Future<void> previousPage() async {
    if (_loading || _previous == null) return;
    await _fetch(++_generation, _previous, _page > 1 ? _page - 1 : 1);
  }
  Future<void> retry() async {
    if (_loading || !canSearch) return;
    await _fetch(++_generation, _failedCursor, _failedPage);
  }
  Future<void> refreshCurrent() async {
    if (_loading || !canSearch) return;
    await _fetch(++_generation, _cursor, _page);
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
