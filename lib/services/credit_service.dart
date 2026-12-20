import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:spot365/model/credit_models.dart';
import 'package:spot365/services/api_urls.dart';

class CreditsApiException implements Exception {}

class CreditService {
  final http.Client _client;
  CreditService({http.Client? client}) : _client = client ?? http.Client();

  Future<CreditSummary> fetchSummary(String token) async {
    final response = await _client.get(Uri.parse(ApiUrls.credits), headers: _headers(token));
    if (response.statusCode != 200) throw CreditsApiException();
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return CreditSummary.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<List<CreditTransactionItem>> fetchHistory(String token, {String? cursor}) async {
    final uri = Uri.parse(ApiUrls.creditHistory).replace(queryParameters: cursor == null ? null : {'cursor': cursor});
    final response = await _client.get(uri, headers: _headers(token));
    if (response.statusCode != 200) throw CreditsApiException();
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final transactions = (body['data'] as Map<String, dynamic>)['transactions'] as List<dynamic>? ?? const [];
    return transactions.whereType<Map<String, dynamic>>().map(CreditTransactionItem.fromJson).toList();
  }

  Map<String, String> _headers(String token) => {'Authorization': 'Bearer $token', 'Accept': 'application/json'};
}
