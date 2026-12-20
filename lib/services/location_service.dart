import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:spot365/services/api_urls.dart';

class LocationService {
  static Future<List<dynamic>> getCitiesSearch(int districtId, {String? searchQuery}) async {
    // Agar search hai toh query string jodo, warna normal call
    String url = "${ApiUrls.baseUrl}/citiessearch/$districtId";
    if (searchQuery != null && searchQuery.isNotEmpty) {
      url += "?search=$searchQuery";
    }

    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      return json.decode(response.body);
    }
    return [];
  }
  Future<LatLng?> searchAddress(String address) async {
    final url = 'https://nominatim.openstreetmap.org/search?q=$address&format=json&limit=1';
    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data.isNotEmpty) {
        return LatLng(double.parse(data[0]['lat']), double.parse(data[0]['lon']));
      }
    }
    return null;
  }
  static Future<List<dynamic>> getStates() async {
    try {
      final res = await http.get(
        Uri.parse("${ApiUrls.baseUrl}/states"), // Ya ApiUrls.getStates
        headers: {"Accept": "application/json"},
      );

      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      }
      return [];
    } catch (e) {
      print("Error fetching states: $e");
      return [];
    }
  }

  // 2. State ID ke basis par Districts fetch karne ke liye
  static Future<List<dynamic>> getDistricts(int stateId) async {
    try {
      final res = await http.get(
        Uri.parse("${ApiUrls.baseUrl}/states/$stateId/districts"),
        headers: {"Accept": "application/json"},
      );

      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      }
      return [];
    } catch (e) {
      print("Error fetching districts: $e");
      return [];
    }
  }

  // 3. District ID ke basis par Cities/Talukas fetch karne ke liye
  static Future<List<dynamic>> getCities(int districtId) async {
    try {
      final res = await http.get(
        Uri.parse("${ApiUrls.baseUrl}/districts/$districtId/cities"),
        headers: {"Accept": "application/json"},
      );

      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      }
      return [];
    } catch (e) {
      print("Error fetching cities: $e");
      return [];
    }
  }

  // 4. Locality Search (Nagar/Village Autocomplete)
  static Future<List<dynamic>> searchLocalities(int cityId, String query) async {
    try {
      final res = await http.get(
        Uri.parse("${ApiUrls.baseUrl}/cities/$cityId/localities/search?q=$query"),
        headers: {"Accept": "application/json"},
      );

      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      }
      return [];
    } catch (e) {
      print("Error searching localities: $e");
      return [];
    }
  }
}