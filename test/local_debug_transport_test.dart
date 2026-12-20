import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/services/api_urls.dart';

void main() {
  test('debug cleartext is limited to the configured LAN host and port', () {
    expect(ApiUrls.isLocalDebugHttp(Uri.parse('http://192.168.1.6:8000/api')), isTrue);
    expect(ApiUrls.isLocalDebugHttp(Uri.parse('http://192.168.1.6:8001/api')), isFalse);
    expect(ApiUrls.isLocalDebugHttp(Uri.parse('http://192.168.1.7:8000/api')), isFalse);
    expect(ApiUrls.isLocalDebugHttp(Uri.parse('http://user@192.168.1.6:8000/api')), isFalse);
    expect(ApiUrls.allowsMedia(Uri.parse('http://192.168.1.6:8000/storage/photo.jpg')), isTrue);
    expect(ApiUrls.allowsMedia(Uri.parse('http://other.example/photo.jpg')), isFalse);
  });
  test('Google HTTP requires independent opt-in and the exact LAN origin', () {
    expect(ApiUrls.allowsGoogleTransport(Uri.parse('https://api.example.com/api')), isTrue);
    expect(ApiUrls.allowsGoogleTransport(Uri.parse('http://192.168.1.6:8000/api')), ApiUrls.allowLocalGoogleHttp);
    expect(ApiUrls.allowsGoogleTransport(Uri.parse('http://other.example/api')), isFalse);
    expect(ApiUrls.allowsGoogleTransport(Uri.parse('https://user@example.com/api')), isFalse);
  });
}
