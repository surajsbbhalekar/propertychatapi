import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:spot365/services/api_urls.dart';

class PropertyChatService {
  Future<bool> addProperty({
    required String token,
    required int groupId,
    required String title,
    required String description,
    required double price,
    required String priceType,
    required String address,
  }) async {
    final response = await http
        .post(
          Uri.parse(ApiUrls.storeProperty),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'spotthreesixtygroup_id': groupId,
            'title': title,
            'description': description,
            'price': price,
            'price_type': priceType,
            'address': address,
          }),
        )
        .timeout(const Duration(seconds: 20));

    return response.statusCode >= 200 && response.statusCode < 300;
  }

  Future<bool> deleteProperty(int propertyId, String token) async {
    final response = await http
        .delete(
          Uri.parse('${ApiUrls.deleteProperty}/$propertyId'),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 20));

    return response.statusCode == 200;
  }

  Future<bool> sendPropertyMessage({
    required String token,
    required int receiverId,
    required int propertyId,
    required String message,
  }) async {
    final response = await http
        .post(
          Uri.parse(ApiUrls.chatsendmsg),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'receiver_id': receiverId,
            'property_id': propertyId,
            'message': message,
          }),
        )
        .timeout(const Duration(seconds: 20));

    return response.statusCode >= 200 && response.statusCode < 300;
  }

  Future<List<dynamic>> fetchUserInquiryList(String token, int propertyId) async {
    final response = await http
        .get(
          Uri.parse('${ApiUrls.chatuserenquiry}/$propertyId'),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) return [];

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      final data = decoded['data'];
      if (data is Map<String, dynamic> && data['data'] is List) {
        return data['data'] as List<dynamic>;
      }
      if (data is List) return data;
    }
    return decoded is List ? decoded : [];
  }

  Future<List<dynamic>> getHistory(
    String token,
    int propertyId,
    int counterpartId,
  ) async {
    try {
      final uri = Uri.parse('${ApiUrls.chatmessagelist}/$propertyId').replace(
        queryParameters: {'counterpart_id': counterpartId.toString()},
      );
      final response = await http
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final data = decoded['data'];
        if (data is List) {
          return List<dynamic>.from(data.reversed);
        }
        if (data is Map<String, dynamic> && data['data'] is List) {
          // Backend cursor pagination is newest-first. Reverse for chat rendering.
          return List<dynamic>.from(data['data'] as List).reversed.toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }
}
