class Brand {
  final String id;
  final String userId;
  final String name;
  final String industry;
  final String tone;
  final String? logoUrl;
  final String subscriptionStatus;
  final DateTime? subscriptionExpiry;
  final DateTime createdAt;

  Brand({
    required this.id,
    required this.userId,
    required this.name,
    required this.industry,
    required this.tone,
    this.logoUrl,
    required this.subscriptionStatus,
    this.subscriptionExpiry,
    required this.createdAt,
  });

  factory Brand.fromJson(Map<String, dynamic> json) {
    return Brand(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      name: json['name'] ?? '',
      industry: json['industry'] ?? '',
      tone: json['tone'] ?? '',
      logoUrl: json['logo_url'],
      subscriptionStatus: json['subscription_status'] ?? 'trial',
      subscriptionExpiry:
          json['subscription_expiry'] != null
              ? DateTime.parse(json['subscription_expiry'])
              : null,
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'industry': industry,
      'tone': tone,
      'logo_url': logoUrl,
      'subscription_status': subscriptionStatus,
      'subscription_expiry': subscriptionExpiry?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }
}

