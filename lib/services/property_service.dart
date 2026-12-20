import 'dart:convert';
//import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spot365/services/api_urls.dart';
import 'dart:io'; // <--- Yeh hona chahiye
import 'package:http/http.dart' as http;
class PropertyService {


  Future<dynamic> creategroup(String groupName, String token,XFile? imageFile) async {
    try {
      String burl=ApiUrls.creatgroup;
     // var request = http.MultipartRequest('POST', Uri.parse("${ApiUrls.creatgroup}"));
      var request = http.MultipartRequest('POST', Uri.parse("${ApiUrls.creatgroup}"));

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
      print("result ${result.body}");

      if (result.statusCode == 200) {
        return json.decode(result.body);
      } else {
        print("History Error: ${result.body}");
        return null;
      }
    } catch (e) {
      print("Connection Error: $e");
      return [];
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
        request.fields[key] = value.toString();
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
      final respStr = await response.stream.bytesToString();

      if (response.statusCode == 201 || response.statusCode == 200) {
        return true;
      } else {
        print("Store Error: ${response}");
        return false;
      }
    } catch (e) {
      print("Connection Error: $e");
      return false;
    }
  }

  Future<Map<String, dynamic>> getProperties(String token, int groupId, {int page = 1}) async {
    try {
      // Endpoint: /groups/{id}/properties?page=1
      final url = Uri.parse("${ApiUrls.getProperty}/${groupId}?page=$page");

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
        print("Error: ${response.statusCode} - ${response.body}");
        return {'data': [], 'last_page': 1};
      }
    } catch (e) {
      print("Service Exception: $e");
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
    } catch (e) {
      print("Delete Service Error: $e");
      return false;
    }
  }

  Future<String?> getGroupMembershipStatus(String token, int groupId) async {
    final response = await http.get(
      Uri.parse("${ApiUrls.checkmembership}/$groupId"),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    );
    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      return decoded['membership_status']?.toString() ?? decoded['data']?['status']?.toString();
    }
    return null;
  }

  Future<String?> joinGroup(String token, int groupId) async {
    final response = await http.post(
      Uri.parse("${ApiUrls.addmembership}/$groupId"),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    );
    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      return decoded['data']?['status']?.toString();
    }
    return null;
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
    } catch (e) {
      print("Service Error: $e");
      return {'data': [], 'last_page': 1};
    }
  }

  Future<Map<String, dynamic>> fetchGlobalGroups(String token, {String query = "", int page = 1}) async {
    try {
      print("ji");
      // URL mein search query aur page number dono bhej rahe hain
      final String url = "${ApiUrls.groupsearch}?search=$query&page=$page";
      print("ji ${url}");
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
        print("data ${decoded}");
        return {
          'data': decoded['data'] ?? [],
          'last_page': decoded['last_page'] ?? 1,
          'current_page': decoded['current_page'] ?? 1,
        };
      }
      return {'data': [], 'last_page': 1};
    } catch (e) {
      print("Service Error: $e");
      return {'data': [], 'last_page': 1};
    }
  }
  Future<bool> leaveGroup(String token, int groupId) async {
    final response = await http.post(
      Uri.parse("${ApiUrls.leavegroups}/${groupId}"),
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
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getMyWishlist(String token) async {
    final response = await http.get(
      Uri.parse('${ApiUrls.mywishlist}'), // Aapka route URL
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    );
    print("Status Code: ${response.statusCode}");
    if (response.statusCode == 200) {
      print("rvesponse data ${response.body}");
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
    } catch (e) {
      print("Wishlist Error: $e");
      return {'success': false, 'message': e.toString()};
    }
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
print("vc ${data}");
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
        print("mServer Error: ${response.body}");
      }
      return null;
    } catch (e) {
      print("Exception in GroupService: $e");
      return null;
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
      Uri.parse('${ApiUrls.Updateproperty}/${id}'),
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
      Uri.parse('${ApiUrls.AddpropertyImage}/${id}'),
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
      Uri.parse('${ApiUrls.RemovePropertyImage}/$id'),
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