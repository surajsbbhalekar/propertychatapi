import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:spot365/services/api_urls.dart';

class ApiService {
  static const Duration timeout = Duration(seconds: 15);

  // Common POST request method
  static Future<Map<String, dynamic>> post({
    required String endpoint,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    try {
      final response = await http
          .post(
        Uri.parse(endpoint.startsWith('http') ? endpoint : '${ApiUrls.baseUrl}/$endpoint'),
        headers: headers ?? {"Content-Type": "application/json"},
        body: jsonEncode(body ?? {}),
      )
          .timeout(timeout);

      return _handleResponse(response);
    } catch (e) {
      return {"success": false, "message": "Unable to reach the service."};
    }
  }

  // Common GET request method
  static Future<Map<String, dynamic>> get({
    required String endpoint,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await http
          .get(
        Uri.parse(endpoint.startsWith('http') ? endpoint : '${ApiUrls.baseUrl}/$endpoint'),
        headers: headers ?? {"Content-Type": "application/json"},
      )
          .timeout(timeout);

      return _handleResponse(response);
    } catch (e) {
      return {"success": false, "message": "Unable to reach the service."};
    }
  }

  // Common response handler
  static Map<String, dynamic> _handleResponse(http.Response response) {
    try {
      final data = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {"success": true, "data": data};
      } else {
        return {
          "success": false,
          "status": response.statusCode,
          "message": data['message'] ?? "Something went wrong",
        };
      }
    } catch (_) {
      return {
        "success": false,
        "message": "Invalid response format",
      };
    }
  }


}
