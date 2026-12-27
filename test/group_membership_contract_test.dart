import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/model/group_membership.dart';

void main() {
  test('raw numeric or string creator ownership is recognized', () {
    expect(GroupMembership.owns({'creator_id': '42'}, 42), isTrue);
    expect(GroupMembership.fromGroup({'is_my_group': '1'}).isOwner, isTrue);
    expect(GroupMembership.owns({'creator_id': 43, 'is_my_group': '0'}, 42), isFalse);
  });
  test('membership uses the API role and status, not envelope success', () {
    final owner = GroupMembership.fromJson({
      'success': true, 'status': 'success', 'is_member': true,
      'membership_status': 'approved', 'role': 'owner',
      'data': {'status': 'approved', 'role': 'owner', 'is_member': true},
    });
    expect(owner.isOwner, isTrue);
    expect(owner.isMember, isTrue);
    expect(GroupMembership.fromJson({'status': 'success', 'data': {'status': 'approved'}}).isMember, isTrue);
    expect(GroupMembership.fromJson({'status': 'success', 'data': {'status': null}}).isMember, isFalse);
  });
  test('public join approves immediately; explicit moderation stays restricted', () {
    expect(GroupMembership.fromJson({'data': {'status': 'approved'}}).isMember, isTrue);
    expect(GroupMembership.fromGroup({'membership_status': 'pending'}).isRestricted, isFalse);
    for (final status in ['blocked', 'rejected']) {
      final membership = GroupMembership.fromJson({'success': false, 'data': {'status': status}});
      expect(membership.isRestricted, isTrue);
      expect(membership.isMember, isFalse);
    }
  });
}
