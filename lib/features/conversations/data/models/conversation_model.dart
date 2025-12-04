class ConversationModel {
  final String id;
  final String brandId;
  final String platform;
  final String platformUserId;
  final String customerName;
  final String? customerAvatar;
  final String status;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final String? orderId;
  final int unreadCount;
  final bool aiEnabled;
  final DateTime createdAt;
  final DateTime updatedAt;

  ConversationModel({
    required this.id,
    required this.brandId,
    required this.platform,
    required this.platformUserId,
    required this.customerName,
    this.customerAvatar,
    required this.status,
    this.lastMessage,
    this.lastMessageAt,
    this.orderId,
    required this.unreadCount,
    required this.aiEnabled,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      id: json['id'] as String,
      brandId: json['brand_id'] as String,
      platform: json['platform'] as String? ?? 'facebook',
      platformUserId: json['platform_user_id'] as String? ?? '',
      customerName: json['customer_name'] as String? ?? 'Unknown',
      customerAvatar: json['customer_avatar'] as String?,
      status: json['status'] as String? ?? 'active',
      lastMessage: json['last_message'] as String?,
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.parse(json['last_message_at'] as String)
          : null,
      orderId: json['order_id'] as String?,
      unreadCount: json['unread_count'] as int? ?? 0,
      aiEnabled: json['ai_enabled'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  String get platformIcon {
    switch (platform) {
      case 'facebook':
        return '📘';
      case 'tiktok':
        return '🎵';
      case 'instagram':
        return '📸';
      default:
        return '💬';
    }
  }

  String get statusLabel {
    switch (status) {
      case 'active':
        return 'Active';
      case 'waiting':
        return 'Waiting';
      case 'closed':
        return 'Closed';
      default:
        return status;
    }
  }

  bool get hasOrder => orderId != null && orderId!.isNotEmpty;
}

class MessageModel {
  final String id;
  final String conversationId;
  final String sender;
  final String content;
  final String? imageUrl;
  final bool isAiGenerated;
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.sender,
    required this.content,
    this.imageUrl,
    required this.isAiGenerated,
    required this.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      sender: json['sender'] as String? ?? 'customer',
      content: json['content'] as String? ?? '',
      imageUrl: json['image_url'] as String?,
      isAiGenerated: json['is_ai_generated'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  bool get isFromCustomer => sender == 'customer';
  bool get isFromBrand => sender == 'brand' || sender == 'ai';
}
