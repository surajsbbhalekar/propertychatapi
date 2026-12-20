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


  static Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await http.post(
      Uri.parse("${ApiUrls.login}"),
      headers: {"Content-Type": "application/json",'Accept':'application/json'},
      body: jsonEncode({"mobile": email, "password": password}),
    ).timeout(const Duration(seconds: 15));

    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> register(
      String name, String email, String phone, String password) async {
    final res = await http.post(
      Uri.parse("${ApiUrls.register}"),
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
      Uri.parse("${ApiUrls.forgotPassword}"),
      headers: {"Content-Type": "application/json",'Accept':'application/json'},
      body: jsonEncode({"email": email}),
    );
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>?> getAuthUser(String token) async {
    try {
      final response = await http.get(
        Uri.parse("${ApiUrls.authuser}"), // Aapka route URL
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
    } catch (e) {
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
    } catch (e) {
      return {'success': false, 'message': 'Network error occurred'};
    }
  }
}
