import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int status;
  final String message;
  const ApiException(this.status, this.message);
  @override
  String toString() => message;
}

class Api {
  static const base = String.fromEnvironment('API_BASE_URL');
  String? token;
  final http.Client client;
  Api({http.Client? client}) : client = client ?? http.Client();

  Future<Map<String, dynamic>> request(String path, {String method = 'GET', Map<String, dynamic>? data}) async {
    final root = Uri.tryParse(base);
    if (root == null || !['http', 'https'].contains(root.scheme) || root.host.isEmpty) {
      throw const ApiException(0, 'Configure API_BASE_URL before starting the app.');
    }
    final uri = Uri.parse('${base.replaceFirst(RegExp(r'/$'), '')}/$path');
    final req = http.Request(method, uri);
    req.headers.addAll({'Accept': 'application/json', if (token != null) 'Authorization': 'Bearer $token'});
    if (data != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(data);
    }
    final response = await client.send(req).then(http.Response.fromStream).timeout(const Duration(seconds: 20));
    Map<String, dynamic> body = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } on FormatException {
      throw ApiException(response.statusCode, 'Invalid server response.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, body['message']?.toString() ?? 'Request failed.');
    }
    return body;
  }
}
