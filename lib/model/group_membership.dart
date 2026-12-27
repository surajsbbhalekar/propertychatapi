/// Public group membership contract returned by Laravel.
class GroupMembership {
  final String? status;
  final String? role;
  const GroupMembership({this.status, this.role});
  bool get isOwner => role == 'owner';
  bool get isMember => isOwner || status == 'approved';
  bool get isRestricted => status == 'blocked' || status == 'rejected';

  static bool flag(dynamic value) => value == true || value == 1 || value == '1' || value == 'true';
  static bool owns(Map group, int? userId) =>
      flag(group['is_my_group']) ||
      (userId != null && group['creator_id']?.toString() == userId.toString());

  factory GroupMembership.fromJson(Map response) {
    final raw = response['data'];
    final data = raw is Map ? raw : const {};
    final role = (response['role'] ?? data['role'])?.toString();
    final value = (response['membership_status'] ?? data['status'])?.toString();
    final status = const ['approved', 'pending', 'blocked', 'rejected'].contains(value)
        ? value : flag(response['is_member'] ?? data['is_member']) ? 'approved' : null;
    return GroupMembership(status: status, role: role);
  }

  factory GroupMembership.fromGroup(Map group, {int? userId}) =>
      owns(group, userId)
          ? const GroupMembership(status: 'approved', role: 'owner')
          : GroupMembership(status: group['membership_status']?.toString());
}
