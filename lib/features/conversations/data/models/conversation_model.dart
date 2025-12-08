class ConversationModel {
  final String id;
  final String brandId;
  final String platform;
  final String? platformThreadId;
  final String? customerPlatformId;
  final String customerName;
  final String? customerProfilePhoto;
  final String state; // API uses 'state' not 'status'
  final String? lastIntent;
  final String? currentProduct;
  final String? customerPhone;
  final String? customerAddress;
  final int messageCount;
  final DateTime? lastMessageAt;
  final String? detectedLanguage;
  final bool convertedToOrder;
  final String? orderId;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Real-time update fields
  final int _unreadCount;
  final bool _aiEnabled;
  final String? _lastMessageContent;

  int get unreadCount => _unreadCount;
  bool get aiEnabled => _aiEnabled;
  String? get lastMessage => _lastMessageContent;

  ConversationModel({
    required this.id,
    required this.brandId,
    required this.platform,
    this.platformThreadId,
    this.customerPlatformId,
    required this.customerName,
    this.customerProfilePhoto,
    required this.state,
    this.lastIntent,
    this.currentProduct,
    this.customerPhone,
    this.customerAddress,
    required this.messageCount,
    this.lastMessageAt,
    this.detectedLanguage,
    required this.convertedToOrder,
    this.orderId,
    required this.createdAt,
    required this.updatedAt,
    int unreadCount = 0,
    bool aiEnabled = true,
    String? lastMessageContent,
  })  : _unreadCount = unreadCount,
        _aiEnabled = aiEnabled,
        _lastMessageContent = lastMessageContent;

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    // Handle latest_message - can be nested object or simple string
    String? lastMsgContent;
    if (json['latest_message'] != null && json['latest_message'] is Map) {
      // New format: nested object with content field
      lastMsgContent = json['latest_message']['content'] as String?;
    } else {
      // Legacy format: simple string fields
      lastMsgContent = json['last_message_content'] as String? ??
          json['last_message'] as String?;
    }

    return ConversationModel(
      id: json['id'] as String,
      brandId: json['brand_id'] as String? ?? '',
      platform: json['platform'] as String? ?? 'facebook',
      platformThreadId: json['platform_thread_id'] as String?,
      customerPlatformId: json['customer_platform_id'] as String?,
      customerName: json['customer_name'] as String? ?? 'Unknown',
      customerProfilePhoto: json['customer_profile_photo'] as String?,
      state: json['state'] as String? ?? 'new',
      lastIntent: json['last_intent'] as String?,
      currentProduct: json['current_product'] as String?,
      customerPhone: json['customer_phone'] as String?,
      customerAddress: json['customer_address'] as String?,
      messageCount: json['message_count'] as int? ?? 0,
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.parse(json['last_message_at'] as String)
          : null,
      detectedLanguage: json['detected_language'] as String?,
      convertedToOrder: json['converted_to_order'] as bool? ?? false,
      orderId: json['order_id'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
      unreadCount: json['unread_count'] as int? ?? 0,
      aiEnabled: json['ai_enabled'] as bool? ?? true,
      lastMessageContent: lastMsgContent,
    );
  }

  /// Create a copy with updated fields (for real-time updates)
  ConversationModel copyWith({
    String? id,
    String? brandId,
    String? platform,
    String? platformThreadId,
    String? customerPlatformId,
    String? customerName,
    String? customerProfilePhoto,
    String? state,
    String? lastIntent,
    String? currentProduct,
    String? customerPhone,
    String? customerAddress,
    int? messageCount,
    DateTime? lastMessageAt,
    String? detectedLanguage,
    bool? convertedToOrder,
    String? orderId,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? unreadCount,
    bool? aiEnabled,
    String? lastMessageContent,
  }) {
    return ConversationModel(
      id: id ?? this.id,
      brandId: brandId ?? this.brandId,
      platform: platform ?? this.platform,
      platformThreadId: platformThreadId ?? this.platformThreadId,
      customerPlatformId: customerPlatformId ?? this.customerPlatformId,
      customerName: customerName ?? this.customerName,
      customerProfilePhoto: customerProfilePhoto ?? this.customerProfilePhoto,
      state: state ?? this.state,
      lastIntent: lastIntent ?? this.lastIntent,
      currentProduct: currentProduct ?? this.currentProduct,
      customerPhone: customerPhone ?? this.customerPhone,
      customerAddress: customerAddress ?? this.customerAddress,
      messageCount: messageCount ?? this.messageCount,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      detectedLanguage: detectedLanguage ?? this.detectedLanguage,
      convertedToOrder: convertedToOrder ?? this.convertedToOrder,
      orderId: orderId ?? this.orderId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      unreadCount: unreadCount ?? this._unreadCount,
      aiEnabled: aiEnabled ?? this._aiEnabled,
      lastMessageContent: lastMessageContent ?? this._lastMessageContent,
    );
  }

  // Alias for backward compatibility
  String? get customerAvatar => customerProfilePhoto;
  String get status => state; // Alias for backward compatibility
  bool get hasOrder => orderId != null && orderId!.isNotEmpty;

  String get platformIcon {
    switch (platform.toLowerCase()) {
      case 'facebook':
        return '📘';
      case 'messenger':
        return '💬';
      case 'tiktok':
        return '🎵';
      case 'instagram':
        return '📸';
      case 'line':
        return '💚';
      default:
        return '💬';
    }
  }

  String get stateLabel {
    switch (state) {
      case 'new':
        return 'New';
      case 'browsing':
        return 'Browsing';
      case 'inquiry':
        return 'Inquiry';
      case 'interested':
        return 'Interested';
      case 'collecting_info':
        return 'Collecting Info';
      case 'order_created':
        return 'Order Created';
      case 'payment_sent':
        return 'Payment Sent';
      case 'paid':
        return 'Paid';
      case 'delivering':
        return 'Delivering';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      case 'abandoned':
        return 'Abandoned';
      default:
        return state;
    }
  }

  // Check if conversation is "active" (for filtering)
  bool get isActive {
    return !['completed', 'cancelled', 'abandoned'].contains(state);
  }
}

class MessageModel {
  final String id;
  final String conversationId;
  final String sender; // 'customer', 'ai', 'human'
  final String type; // 'text', 'image', 'product', 'payment', 'quick_reply'
  final String content;
  final String? platformMessageId;
  final String? detectedIntent;
  final double? intentConfidence;
  final Map<String, dynamic>? extractedEntities;
  final String? detectedLanguage;
  final double? sentimentScore;
  final String?
      deliveryStatus; // 'sending', 'sent', 'delivered', 'read', 'failed'
  final DateTime? deliveredAt;
  final String? aiModel;
  final int? aiLatencyMs;
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.sender,
    this.type = 'text',
    required this.content,
    this.platformMessageId,
    this.detectedIntent,
    this.intentConfidence,
    this.extractedEntities,
    this.detectedLanguage,
    this.sentimentScore,
    this.deliveryStatus,
    this.deliveredAt,
    this.aiModel,
    this.aiLatencyMs,
    required this.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      sender: json['sender'] as String? ?? 'customer',
      type: json['type'] as String? ?? 'text',
      content: json['content'] as String? ?? '',
      platformMessageId: json['platform_message_id'] as String?,
      detectedIntent: json['detected_intent'] as String?,
      intentConfidence: (json['intent_confidence'] as num?)?.toDouble(),
      extractedEntities: json['extracted_entities'] as Map<String, dynamic>?,
      detectedLanguage: json['detected_language'] as String?,
      sentimentScore: (json['sentiment_score'] as num?)?.toDouble(),
      deliveryStatus: json['delivery_status'] as String?,
      deliveredAt: json['delivered_at'] != null
          ? DateTime.parse(json['delivered_at'] as String)
          : null,
      aiModel: json['ai_model'] as String?,
      aiLatencyMs: json['ai_latency_ms'] as int?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  bool get isFromCustomer => sender == 'customer';
  bool get isFromBrand => sender == 'ai' || sender == 'human';
  bool get isAiGenerated => sender == 'ai';
  bool get isHumanResponse => sender == 'human';

  String? get imageUrl => type == 'image' ? content : null;
}
