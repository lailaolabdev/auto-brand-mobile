class Post {
  final String id;
  final String brandId;
  final DateTime scheduledTime;
  final String status;
  final String? imageUrl;
  final String caption;
  final String platformTarget;
  final String? externalPostId;
  final DateTime createdAt;

  Post({
    required this.id,
    required this.brandId,
    required this.scheduledTime,
    required this.status,
    this.imageUrl,
    required this.caption,
    required this.platformTarget,
    this.externalPostId,
    required this.createdAt,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['id'] ?? '',
      brandId: json['brand_id'] ?? '',
      scheduledTime: DateTime.parse(json['scheduled_time']),
      status: json['status'] ?? 'draft',
      imageUrl: json['image_url'],
      caption: json['caption'] ?? '',
      platformTarget: json['platform_target'] ?? 'facebook',
      externalPostId: json['external_post_id'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'brand_id': brandId,
      'scheduled_time': scheduledTime.toIso8601String(),
      'status': status,
      'image_url': imageUrl,
      'caption': caption,
      'platform_target': platformTarget,
      'external_post_id': externalPostId,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

