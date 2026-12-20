class PropertyImageModeration {
  final int id;
  final String status;
  final String? category;
  final String? message;
  final String? url;

  const PropertyImageModeration({required this.id, required this.status, this.category, this.message, this.url});

  factory PropertyImageModeration.fromJson(Map<String, dynamic> json) => PropertyImageModeration(
    id: json['id'] is int ? json['id'] : int.tryParse('${json['id']}') ?? 0,
    status: const {'pending', 'processing', 'approved', 'rejected', 'manual_review', 'failed'}.contains(json['status']?.toString()) ? json['status'].toString() : 'manual_review',
    category: json['category']?.toString(), message: json['message']?.toString(), url: json['url']?.toString(),
  );

  String get displayMessage => switch (status) {
    'pending' || 'processing' => 'Image is being reviewed',
    'manual_review' => 'Image is awaiting review',
    'rejected' || 'failed' => 'Image could not be published',
    _ => '',
  };

  bool get isApproved => status == 'approved' && url != null && url!.isNotEmpty;
}
