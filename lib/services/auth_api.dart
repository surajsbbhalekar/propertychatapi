import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:spot365/services/api_urls.dart';

class AuthApi {
  static Future<void> logout(String token) async {
    final response = await http.post(Uri.parse(ApiUrls.logout), headers: {
      'Authorization': 'Bearer $token', 'Accept': 'application/json',
    }).timeout(const Duration(seconds: 15));
    if (response.statusCode != 401 && response.statusCode != 403 && (response.statusCode < 200 || response.statusCode >= 300)) {
      throw StateError('Logout failed');
    }
  }


  static Future<String> googleClientId() async {
    final uri = Uri.parse(ApiUrls.googleMobileConfig);
    if (!ApiUrls.allowsGoogleTransport(uri)) throw StateError('Google login requires HTTPS or explicit trusted-LAN debug opt-in');
    final response = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw StateError('Google login unavailable');
    final data = jsonDecode(response.body);
    final id = data is Map ? data['client_id'] : null;
    if (id is! String || !id.endsWith('.apps.googleusercontent.com')) throw StateError('Google login not configured');
    return id;
  }

  static Future<Map<String, dynamic>> googleLogin(String idToken, {bool web = false}) async {
    final uri = Uri.parse(web ? ApiUrls.googleWebLogin : ApiUrls.googleMobileLogin);
    if (!ApiUrls.allowsGoogleTransport(uri)) throw StateError('Google login requires HTTPS or explicit trusted-LAN debug opt-in');
    final response = await http.post(uri, headers: {'Accept': 'application/json', 'Content-Type': 'application/json'}, body: jsonEncode({'id_token': idToken})).timeout(const Duration(seconds: 20));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic> && data['token'] is String && (data['token'] as String).isNotEmpty) return data;
    }
    return {'status': false, 'message': response.statusCode == 409 ? 'This email already has an account. Sign in using your existing account.' : response.statusCode == 403 ? 'Google sign-in is not available for this account.' : 'Google sign-in failed. Please try again.'};
  }

  static Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await http.post(
      Uri.parse(ApiUrls.login),
      headers: {"Content-Type": "application/json",'Accept':'application/json'},
      body: jsonEncode({"mobile": email, "password": password}),
    ).timeout(const Duration(seconds: 15));

    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> register(
      String name, String email, String phone, String password) async {
    final res = await http.post(
      Uri.parse(ApiUrls.register),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "name": name,
        "email": email,
        "mobile": phone,
        "password": password,
        "password_confirmation":password
      }),
    ).timeout(const Duration(seconds: 15));
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> forgotPassword(String email) async {
    final res = await http.post(
      Uri.parse(ApiUrls.forgotPassword),
      headers: {"Content-Type": "application/json",'Accept':'application/json'},
      body: jsonEncode({"email": email}),
    );
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>?> getAuthUser(String token) async {
    try {
      final response = await http.get(
        Uri.parse(ApiUrls.authuser), // Aapka route URL
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final decodedData = jsonDecode(response.body);
        // Laravel {'data': $user} bhej raha hai, toh hum result['data'] return karenge
        return decodedData['data'];
      } else {
        return null;
      }
    } catch (_) {
      return null;
    }
  }
  static Future<bool> updateProfile({
    required String name,
    required String email,
    required String mobile,
    XFile? imageFile,
    required String token
  }) async {
    var request = http.MultipartRequest('POST', Uri.parse(ApiUrls.updateProfile));
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'application/json';

    request.fields['name'] = name;
    request.fields['email'] = email;
    request.fields['mobile'] = mobile;

    if (imageFile != null) {
      request.files.add(await http.MultipartFile.fromPath('profileimg', imageFile.path));
    }

    var response = await request.send();
    return response.statusCode == 200;
  }
 static  Future<Map<String, dynamic>> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
    required String token,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiUrls.updatePassword), // Aapka API endpoint
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'current_password': currentPassword,
          'new_password': newPassword,
          'new_password_confirmation': confirmPassword, // Laravel "confirmed" rule ke liye zaroori hai
        }),
      );

      final result = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {'success': true, 'message': result['message']};
      } else {
        // Validation error ya koi aur error handle karein
        return {
          'success': false,
          'message': result['message'] ?? 'Password update failed'
        };
      }
    } catch (_) {
      return {'success': false, 'message': 'Network error occurred'};
    }
  }
}
