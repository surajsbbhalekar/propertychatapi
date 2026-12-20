import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spot365/services/credit_service.dart';

void main() {
  test('API errors are surfaced safely', () async {
    final service = CreditService(client: MockClient((_) async => http.Response('{"message":"failed"}', 500)));
    await expectLater(service.fetchSummary('token'), throwsA(isA<CreditsApiException>()));
  });
}
