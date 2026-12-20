import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:spot365/model/ad.dart';
import 'package:spot365/services/api_urls.dart';

class AdClickResult {
  const AdClickResult(this.destination);

  final Uri? destination;
}

class AdService {
  AdService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Map<String, String> _headers(String token) => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Future<AppAd?> fetch(String placement, String token) async {
    try {
      final r = await _client
          .get(
            Uri.parse(
              '${ApiUrls.ads}?placement=${Uri.encodeQueryComponent(placement)}',
            ),
            headers: _headers(token),
          )
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final decoded = jsonDecode(r.body);
      final data = decoded is Map<String, dynamic> ? decoded['data'] : null;
      return data is Map<String, dynamic> ? AppAd.fromJson(data) : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> impression(AppAd ad, String token, String key) async =>
      _track(ad, token, key, 'impression');

  Future<AdClickResult> click(AppAd ad, String token, String key) async {
    try {
      final r = await _client
          .post(
            Uri.parse('${ApiUrls.ads}/${ad.id}/click'),
            headers: _headers(token),
            body: jsonEncode({
              'placement': ad.placement,
              'idempotency_key': key,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (r.statusCode < 200 || r.statusCode >= 300) {
        return const AdClickResult(null);
      }
      final value =
          (jsonDecode(r.body) as Map<String, dynamic>)['destination_url'];
      final uri = value is String ? Uri.tryParse(value) : null;
      return AdClickResult(_safe(uri) ? uri : null);
    } catch (_) {
      return const AdClickResult(null);
    }
  }

  Future<bool> _track(AppAd ad, String token, String key, String action) async {
    try {
      final r = await _client
          .post(
            Uri.parse('${ApiUrls.ads}/${ad.id}/$action'),
            headers: _headers(token),
            body: jsonEncode({
              'placement': ad.placement,
              'idempotency_key': key,
            }),
          )
          .timeout(const Duration(seconds: 8));
      return r.statusCode >= 200 && r.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  bool _safe(Uri? uri) =>
      uri != null &&
      uri.userInfo.isEmpty && !uri.authority.contains('@') &&
      (uri.scheme == 'https' && uri.host.isNotEmpty ||
          uri.scheme == 'spot365' &&
              const {'property', 'group'}.contains(uri.host));
}
