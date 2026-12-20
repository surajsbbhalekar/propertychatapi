import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/model/property_image_moderation.dart';

void main() {
  test('parses approved public URL', () {
    final image = PropertyImageModeration.fromJson({'id': 1, 'status': 'approved', 'url': 'https://example.test/image.jpg'});
    expect(image.isApproved, isTrue);
    expect(image.url, startsWith('https://'));
  });

  test('provides safe pending and rejected messages', () {
    expect(PropertyImageModeration.fromJson({'id': 2, 'status': 'pending'}).displayMessage, 'Image is being reviewed');
    expect(PropertyImageModeration.fromJson({'id': 3, 'status': 'rejected'}).displayMessage, 'Image could not be published');
    expect(PropertyImageModeration.fromJson({'id': 4, 'status': 'unexpected'}).status, 'manual_review');
  });
}
