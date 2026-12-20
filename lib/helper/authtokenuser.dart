import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Authtokenuser {
  static final FlutterSecureStorage _storage = FlutterSecureStorage();

  static Future<String?> getToken() async {
    return await _storage.read(key: "authtoken");
  }

  static Future<void> setToken(String value) async {
    await _storage.write(key: 'authtoken', value: value);
  }

  static Future<void> removetoken() async {
    await _storage.delete(key: 'authtoken');
  }

  static Future<Map<String, String>> setAuthHeader() async {
    String? tokenData = await _storage.read(key: "authtoken");

    return {
      HttpHeaders.authorizationHeader: tokenData ?? '',
      HttpHeaders.contentTypeHeader: 'application/json',
    };
  }

  static Map<String, String> getheaders(String? token) {
    Map<String, String> headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (token != null && token.isNotEmpty) {
      headers[HttpHeaders.authorizationHeader] = "Bearer $token";
    }

    return headers;
  }
}
