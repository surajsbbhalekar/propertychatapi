import 'dart:convert';
//import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spot365/services/api_urls.dart';
import '../model/group_membership.dart';

class PropertyService {


  Future<dynamic> creategroup(String groupName, String token,XFile? imageFile) async {
    try {
     // var request = http.MultipartRequest('POST', Uri.parse(ApiUrls.creatgroup));
      var request = http.MultipartRequest('POST', Uri.parse(ApiUrls.creatgroup));

      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });

      request.fields['name'] = groupName;

      if (imageFile != null) {
        // Solution: Read bytes instead of using path directly
        final bytes = await imageFile.readAsBytes();

        request.files.add(http.MultipartFile.fromBytes(
          'group_image',
          bytes,
          filename: imageFile.name, // XFile ka original name use karein
        ));
      }

      var response = await request.send();
    //  var streamedResponse = await http.Response.fromStream(response);
      var result=await http.Response.fromStream(response);

      if (result.statusCode == 200) {
        return json.decode(result.body);
      } else {
        return null;
      }
    } catch (_) {
      return null;
    }
  }



  Future<bool> storeProperty(Map<String, dynamic> data, List<XFile> images,String token) async {
    try {
      var request = http.MultipartRequest('POST', Uri.parse(ApiUrls.storeProperty));

      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });
      // 1. Data Conversion (Map<String, dynamic> to Map<String, String>)
      data.forEach((key, value) {
        if (value != null) request.fields[key] = value.toString();
      });

      // 2. Multi-Platform Image Handling
      for (var image in images) {
        if (kIsWeb) {
          // WEB CONDITION: Bytes use honge kyunki 'path' support nahi hai
          var bytes = await image.readAsBytes();
          request.files.add(http.MultipartFile.fromBytes(
            'property_images[]',
            bytes,
            filename:image.path.split('/').last, //image.name,
            contentType: MediaType('image', 'jpeg'),
          ));
        } else {
          // MOBILE CONDITION: Direct path use hoga
          request.files.add(await http.MultipartFile.fromPath(
              'property_images[]',
              image.path
          ));
        }
      }

      final response = await request.send();
     // var response = await request.send();

      // Response check karne ke liye (Debug)
      await response.stream.drain<void>();

      if (response.statusCode == 201 || response.statusCode == 200) {
        return true;
      } else {
        return false;
      }
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getProperties(String token, int groupId, {int page = 1}) async {
    try {
      // Endpoint: /groups/{id}/properties?page=1
      final url = Uri.parse("${ApiUrls.getProperty}/$groupId?page=$page");

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> decoded = json.decode(response.body);
        // Laravel paginate() response 'data' object ke andar 'data' array deta hai
        return {
          'data': decoded['data']['data'] ?? [],
          'last_page': decoded['data']['last_page'] ?? 1,
          'current_page': decoded['data']['current_page'] ?? 1,
        };
      } else {


        return {'data': [], 'last_page': 1};
      }
    } catch (_) {
      return {'data': [], 'last_page': 1};
    }
  }
  Future<bool> deleteProperty(int id, String token) async {
    final url = Uri.parse("${ApiUrls.deleteProperty}/$id");

    try {
      final response = await http.delete(
        Uri.parse("$url"),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<GroupMembership> getGroupMembership(String token, int groupId) async {
    final response = await http.get(
      Uri.parse("${ApiUrls.checkmembership}/$groupId"),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 20));
    final decoded = jsonDecode(response.body);
    if (response.statusCode != 200 || decoded is! Map || decoded['success'] != true) {
      throw Exception(decoded is Map ? decoded['message'] ?? 'Could not check membership' : 'Could not check membership');
    }
    return GroupMembership.fromJson(decoded);
  }

  Future<String?> getGroupMembershipStatus(String token, int groupId) async {
    try { return (await getGroupMembership(token, groupId)).status; }
    catch (_) { return null; }
  }

  Future<String?> joinGroup(String token, int groupId) async {
    final response = await http.post(
      Uri.parse("${ApiUrls.addmembership}/$groupId"),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 20));
    final decoded = jsonDecode(response.body);
    if (decoded is Map) {
      final membership = GroupMembership.fromJson(decoded);
      if (response.statusCode == 200 && membership.isMember) return 'approved';
      if (response.statusCode == 403 && membership.isRestricted) return membership.status;
    }
    throw Exception(decoded is Map ? decoded['message'] ?? 'Could not join group' : 'Could not join group');
  }

  Future<Map<String, dynamic>> fetchMyGroups(String token, {int page = 1}) async {
    try {
      // URL mein page number pass karein: ?page=1
      final url = Uri.parse("${ApiUrls.getMyGroups}?page=$page");

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> decoded = json.decode(response.body);
        return {
          'data': decoded['data'] ?? [],
          'last_page': decoded['last_page'] ?? 1,
          'current_page': decoded['current_page'] ?? 1,
        };
      }
      return {'data': [], 'last_page': 1};
    } catch (_) {
      return {'data': [], 'last_page': 1};
    }
  }

  Future<Map<String, dynamic>> fetchGlobalGroups(String token, {String query = "", int page = 1}) async {
    try {
      // URL mein search query aur page number dono bhej rahe hain
      final String url = "${ApiUrls.groupsearch}?search=$query&page=$page";
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> decoded = json.decode(response.body);
        return {
          'data': decoded['data'] ?? [],
          'last_page': decoded['last_page'] ?? 1,
          'current_page': decoded['current_page'] ?? 1,
        };
      }
      return {'data': [], 'last_page': 1};
    } catch (_) {
      return {'data': [], 'last_page': 1};
    }
  }
  Future<bool> leaveGroup(String token, int groupId) async {
    final response = await http.post(
      Uri.parse("${ApiUrls.leavegroups}/$groupId"),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    );

    return response.statusCode == 200;
  }

  Future<bool> deleteGroup(String token, int groupId) async {
    try {
      final response = await http.delete(
        Uri.parse("${ApiUrls.deletegroup}/$groupId"),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getMyWishlist(String token) async {
    final response = await http.get(
      Uri.parse(ApiUrls.mywishlist), // Aapka route URL
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    );
    if (response.statusCode == 200) {


      return json.decode(response.body);
    } else {
      return {'success': false, 'message': 'Failed to load wishlist'};
    }
  }


  Future<Map<String, dynamic>> toggleWishlist(String token, int propertyId) async {
    try {
      final response = await http.post(
        Uri.parse("${ApiUrls.baseUrl}/togglewishlist"),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'property_id': propertyId,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        // Backend se humein 'status': 'liked' ya 'unliked' mil raha hai
        return {
          'success': true,
          'status': data['status'], // liked or unliked
          'message': data['message']
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? "Something went wrong"
        };
      }
    } catch (_) {
      return {'success': false, 'message': 'Network request failed'};
    }
  }

  /// Search-only, cursor-paginated mobile directory. Never requests a total
  /// count or downloads every group. The legacy method below remains intact.
  static Future<Map<String, dynamic>> discoverGroups({
    required String token,
    required String query,
    String? cursor,
  }) async {
    final uri = Uri.parse('${ApiUrls.baseUrl}/groups/discover').replace(
      queryParameters: {'search': query, if (cursor != null) 'cursor': cursor},
    );
    final response = await http.get(uri, headers: {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
    }).timeout(const Duration(seconds: 20));
    final raw = jsonDecode(response.body);
    if (response.statusCode != 200 || raw is! Map || raw['data'] is! List) {
      throw Exception(raw is Map ? raw['message'] ?? 'Unable to search groups' : 'Unable to search groups');
    }
    return Map<String, dynamic>.from(raw);
  }

  static Future<Map<String, dynamic>?> searchGroups({
    String? token,
    String? query,
    int page = 1,
  }) async {
    try {
      // 1. URL Build karna (Search aur Page ke saath)
      // Example: /api/groups?page=1&search=residential
      String url = "${ApiUrls.baseUrl}/search-groups?page=$page";

      if (query != null && query.isNotEmpty) {
        url += "&search=$query";
      }

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',

          'Accept': 'application/json',
          'Content-Type': 'application/json',
          // 'Authorization': 'Bearer $token', // Agar login required hai toh
        },
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // Laravel Paginate structure check karein
        if (data['status'] == true) {
          return {
            'groups': data['data']['data'], // Main list
            'current_page': data['data']['current_page'],
            'last_page': data['data']['last_page'],
            'total': data['data']['total'],
          };
        }
      } else {


      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Authorized detail read. UI can distinguish an unavailable listing
  /// from network/API failures without falling back to stale private data.
  static Future<Map<String, dynamic>> fetchPropertyDetails(int id, String token) async {
    final response = await http.get(Uri.parse('${ApiUrls.propertyDetails}/$id'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 20));
    final raw = jsonDecode(response.body);
    if (response.statusCode != 200 || raw is! Map || raw['data'] is! Map) {
      throw Exception(response.statusCode == 403 || response.statusCode == 404
          ? 'This property is no longer available to you.'
          : raw is Map ? raw['message'] ?? 'Could not load property details' : 'Could not load property details');
    }
    return Map<String, dynamic>.from(raw['data'] as Map);
  }

  /// Only changes the explicitly selected coordinate pair, not the address,
  /// price or other listing fields. The API enforces ownership and moderation.
  static Future<void> savePropertyPin(int id, String token, double latitude, double longitude) async {
    final response = await http.post(Uri.parse('${ApiUrls.updateProperty}/$id'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json', 'Content-Type': 'application/json'},
      body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
    ).timeout(const Duration(seconds: 20));
    final raw=jsonDecode(response.body);
    if(response.statusCode!=200 || raw is! Map || raw['success']!=true) {
      throw Exception(raw is Map ? raw['message'] ?? 'Could not save map pin.' : 'Could not save map pin.');
    }
  }

  Future<Map<String, dynamic>?> getPropertyDetail(int id, String token) async {
    final response = await http.get(
      Uri.parse('${ApiUrls.propertyDetails}/$id'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    );
    if (response.statusCode == 200) {
      return json.decode(response.body)['data'];
    }
    return null;
  }

  Future<bool> updateProperty(int id, String token, Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse('${ApiUrls.updateProperty}/$id'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
      body: data,
    );
    return response.statusCode == 200;
  }

  Future<bool> addPropertyImages(int id, String token, List<XFile> images) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiUrls.addPropertyImage}/$id'),
    );

    request.headers.addAll({
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
    });

    for (var image in images) {
      if (kIsWeb) {
        // --- WEB KE LIYE: Bytes use karein ---
        var bytes = await image.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes(
          'property_images[]',
          bytes,
          filename: image.name,
        ));
      } else {
        // --- MOBILE KE LIYE: Path use karein ---
        request.files.add(await http.MultipartFile.fromPath(
          'property_images[]',
          image.path,
        ));
      }
    }

    var response = await request.send();
    return response.statusCode == 200;
  }

  Future<bool> removePropertyImage(int id, String token, String imageUrl) async {
    final response = await http.post(
      Uri.parse('${ApiUrls.removePropertyImage}/$id'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
      // Laravel ko 'image_url' parameter chahiye delete karne ke liye
      body: {'image_url': imageUrl},
    );
    return response.statusCode == 200;
  }


}