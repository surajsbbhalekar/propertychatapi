import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spot365/helper/authtokenuser.dart';
import '../services/auth_api.dart';

class AuthProvider with ChangeNotifier {
  bool _loading = false;
  bool get loading => _loading;
  String? _token;
  String? get getToken =>_token;
  void clearSession() { _token = null; notifyListeners(); }
  Future<bool> login(BuildContext context, String email, String password) async {
    _loading = true;
    notifyListeners();
    try {
      final res = await AuthApi.login(email, password);
      if (res['status'] == true) {
        _loading = false;
        _token = res['token'];
        await Authtokenuser.setToken(_token!);
        notifyListeners();

        return true;
      } else {
        _loading = false;
        notifyListeners();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(res['message'] ?? "Login failed"),
            backgroundColor: Colors.redAccent,
          ));
        }
        return false;
      }
    } catch (_) {
      _loading = false;
      notifyListeners();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Something went wrong")),
        );
      }
      return false;
    }
  }

  Future<Map<String, dynamic>?> getUserDetails(String token) async {
    _loading = true;
    notifyListeners();

    try {
      final result = await AuthApi.getAuthUser(token);
      _loading = false;
      notifyListeners();
      return result;
      /*if (result['status'] == true) {
        _loading = false;
        notifyListeners();
        return result['data']; // User details return kar rahe hain
      } else {
        _loading = false;
        notifyListeners();
        return null;
      }*/
    } catch (_) {
      _loading = false;
      notifyListeners();
      return null;
    }
  }

  Future<bool> updateProfile({
    required String name,
    required String email,
    required String mobile,
    XFile? imageFile,
    required String token,
  }) async {
    _loading = true;
    notifyListeners();

    bool success = await AuthApi.updateProfile(
      name: name,
      email: email,
      mobile: mobile,
      imageFile: imageFile,
      token: token,
    );

    _loading = false;
    notifyListeners();
    return success;
  }

  // Password Update Logic
  Future<Map<String, dynamic>> updatePassword(String currentPass, String newPass, String confirmPass, String token) async {
    _loading = true;
    notifyListeners();

    final result = await AuthApi.updatePassword(
      currentPassword: currentPass,
      newPassword: newPass,
      confirmPassword: confirmPass,
      token: token,
    );

    _loading = false;
    notifyListeners();
    return result;
  }

  Future<bool> register(BuildContext context, String name, String email,
      String phone, String password) async {
    _loading = true;
    notifyListeners();
    try {
      final res = await AuthApi.register(name, email, phone, password);
      _loading = false;
      notifyListeners();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(res['message'] ?? "Registration completed"),
          backgroundColor: res['status'] == true ? Colors.green : Colors.red,
        ));
      }
      if (res['status'] == true) {

        _token = res['token'];
        await Authtokenuser.setToken(_token!);
        return true;
      }else{
        return false;
      }
    } catch (_) {
      _loading = false;
      notifyListeners();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Something went wrong")),
        );
      }
      return false;
    }
  }
}

