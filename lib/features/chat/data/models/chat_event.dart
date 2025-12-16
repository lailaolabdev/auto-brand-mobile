/// Models for real-time chat events received via WebSocket

/// Base class for all chat events
abstract class ChatEvent {
  final String type;
  final DateTime timestamp;
  final String brandId;

  ChatEvent({
    required this.type,
    required this.timestamp,
    required this.brandId,
  });

  factory ChatEvent.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String;
    final timestamp = json['timestamp'] != null
        ? DateTime.parse(json['timestamp'] as String)
        : DateTime.now();
    final brandId = json['brand_id'] as String? ?? '';
    final data = json['data'] as Map<String, dynamic>? ?? {};

    switch (type) {
      case 'new_message':
      case 'new_comment': // Facebook/Instagram comments
      case 'new_dm': // Direct messages
      case 'customer_message': // Alternative event name
        return NewMessageEvent.fromJson(json, timestamp, brandId, data);
      case 'ai_response':
        return AIResponseEvent.fromJson(json, timestamp, brandId, data);
      case 'typing':
        return TypingEvent.fromJson(json, timestamp, brandId, data);
      case 'message_read':
        return MessageReadEvent.fromJson(json, timestamp, brandId, data);
      case 'conversation_updated':
        return ConversationUpdatedEvent.fromJson(
            json, timestamp, brandId, data);
      case 'unread_count_update':
        return UnreadCountUpdateEvent.fromJson(json, timestamp, brandId, data);
      case 'new_order':
        return NewOrderEvent.fromJson(json, timestamp, brandId, data);
      case 'order_update':
        return OrderUpdateEvent.fromJson(json, timestamp, brandId, data);
      case 'connected':
        return ConnectedEvent.fromJson(json, timestamp, brandId);
      case 'pong':
        return PongEvent.fromJson(json, timestamp, brandId);
      case 'mark_read_ack':
        return MarkReadAckEvent.fromJson(json, timestamp, brandId);
      case 'subscribe_ack':
        return SubscribeAckEvent.fromJson(json, timestamp, brandId);
      case 'error':
        return ErrorEvent.fromJson(json, timestamp, brandId);
      default:
        return UnknownEvent(
          type: type,
          timestamp: timestamp,
          brandId: brandId,
          rawData: json,
        );
    }
  }
}

/// New customer message received
class NewMessageEvent extends ChatEvent {
  final String conversationId;
  final String customerName;
  final String message;
  final String platform;
  final String? messageId;
  final String? customerAvatar;

  // Backend's authoritative conversation metadata (Hybrid approach)
  final int?
      conversationUnreadCount; // Current unread count for this conversation
  final int? conversationMessageCount; // Total messages in this conversation
  final DateTime? conversationLastMessageAt; // Last message timestamp

  NewMessageEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.conversationId,
    required this.customerName,
    required this.message,
    required this.platform,
    this.messageId,
    this.customerAvatar,
    this.conversationUnreadCount,
    this.conversationMessageCount,
    this.conversationLastMessageAt,
  });

  factory NewMessageEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    return NewMessageEvent(
      type: 'new_message',
      timestamp: timestamp,
      brandId: brandId,
      conversationId: data['conversation_id'] as String? ?? '',
      customerName: data['customer_name'] as String? ?? 'Customer',
      message: data['message'] as String? ?? '',
      platform: data['platform'] as String? ?? 'facebook',
      messageId: data['message_id'] as String?,
      customerAvatar: data['customer_avatar'] as String?,
      // Parse backend's authoritative counts (Hybrid approach)
      conversationUnreadCount: data['conversation_unread_count'] as int?,
      conversationMessageCount: data['conversation_message_count'] as int?,
      conversationLastMessageAt: data['conversation_last_message_at'] != null
          ? DateTime.parse(data['conversation_last_message_at'] as String)
          : null,
    );
  }
}

/// AI auto-reply sent
class AIResponseEvent extends ChatEvent {
  final String conversationId;
  final String messageId;
  final String content;
  final String? aiModel;
  final int? aiLatencyMs;

  AIResponseEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.conversationId,
    required this.messageId,
    required this.content,
    this.aiModel,
    this.aiLatencyMs,
  });

  factory AIResponseEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    return AIResponseEvent(
      type: 'ai_response',
      timestamp: timestamp,
      brandId: brandId,
      conversationId: data['conversation_id'] as String? ?? '',
      messageId: data['message_id'] as String? ?? '',
      content: data['content'] as String? ?? '',
      aiModel: data['ai_model'] as String?,
      aiLatencyMs: data['ai_latency_ms'] as int?,
    );
  }
}

/// Typing indicator
class TypingEvent extends ChatEvent {
  final String conversationId;
  final String customerName;
  final bool isTyping;

  TypingEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.conversationId,
    required this.customerName,
    required this.isTyping,
  });

  factory TypingEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    return TypingEvent(
      type: 'typing',
      timestamp: timestamp,
      brandId: brandId,
      conversationId: data['conversation_id'] as String? ?? '',
      customerName: data['customer_name'] as String? ?? 'Customer',
      isTyping: data['is_typing'] as bool? ?? false,
    );
  }
}

/// Message read receipt
class MessageReadEvent extends ChatEvent {
  final String conversationId;
  final List<String> messageIds;
  final String readBy;

  MessageReadEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.conversationId,
    required this.messageIds,
    required this.readBy,
  });

  factory MessageReadEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    return MessageReadEvent(
      type: 'message_read',
      timestamp: timestamp,
      brandId: brandId,
      conversationId: data['conversation_id'] as String? ?? '',
      messageIds: (data['message_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      readBy: data['read_by'] as String? ?? 'customer',
    );
  }
}

/// Conversation state updated
class ConversationUpdatedEvent extends ChatEvent {
  final String conversationId;
  final Map<String, dynamic> changes;

  ConversationUpdatedEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.conversationId,
    required this.changes,
  });

  factory ConversationUpdatedEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    return ConversationUpdatedEvent(
      type: 'conversation_updated',
      timestamp: timestamp,
      brandId: brandId,
      conversationId: data['conversation_id'] as String? ?? '',
      changes: data['changes'] as Map<String, dynamic>? ?? {},
    );
  }

  String? get newState => changes['state'] as String?;
  int? get unreadCount => changes['unread_count'] as int?;
  bool? get aiEnabled => changes['ai_enabled'] as bool?;
}

/// Unread count update
class UnreadCountUpdateEvent extends ChatEvent {
  final int totalUnread;
  final int conversationsWithUnread;
  final Map<String, int> byPlatform;

  UnreadCountUpdateEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.totalUnread,
    required this.conversationsWithUnread,
    required this.byPlatform,
  });

  factory UnreadCountUpdateEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    final byPlatformRaw = data['by_platform'] as Map<String, dynamic>? ?? {};
    final byPlatform = byPlatformRaw.map(
      (key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0),
    );

    return UnreadCountUpdateEvent(
      type: 'unread_count_update',
      timestamp: timestamp,
      brandId: brandId,
      totalUnread: data['total_unread'] as int? ?? 0,
      conversationsWithUnread: data['conversations_with_unread'] as int? ?? 0,
      byPlatform: byPlatform,
    );
  }
}

/// New order created
class NewOrderEvent extends ChatEvent {
  final String orderId;
  final String orderNumber;
  final int totalAmount;
  final bool isAutoOrder;
  final String customerName;

  NewOrderEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.orderId,
    required this.orderNumber,
    required this.totalAmount,
    required this.isAutoOrder,
    required this.customerName,
  });

  factory NewOrderEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    return NewOrderEvent(
      type: 'new_order',
      timestamp: timestamp,
      brandId: brandId,
      orderId: data['order_id'] as String? ?? '',
      orderNumber: data['order_number'] as String? ?? '',
      totalAmount: data['total_amount'] as int? ?? 0,
      isAutoOrder: data['is_auto_order'] as bool? ?? false,
      customerName: data['customer_name'] as String? ?? 'Customer',
    );
  }
}

/// Order status updated
class OrderUpdateEvent extends ChatEvent {
  final String orderId;
  final String orderNumber;
  final String status;

  OrderUpdateEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.orderId,
    required this.orderNumber,
    required this.status,
  });

  factory OrderUpdateEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
    Map<String, dynamic> data,
  ) {
    return OrderUpdateEvent(
      type: 'order_update',
      timestamp: timestamp,
      brandId: brandId,
      orderId: data['order_id'] as String? ?? '',
      orderNumber: data['order_number'] as String? ?? '',
      status: data['status'] as String? ?? '',
    );
  }
}

/// Connection established
/// Connected event - received when WebSocket connection is established
/// May include sync hints for missed messages
class ConnectedEvent extends ChatEvent {
  final String userId;
  final String message;

  /// NEW: Whether sync is required (missed messages while offline)
  final bool syncRequired;

  /// NEW: List of conversation IDs that need to be synced
  final List<String> conversationsToSync;

  ConnectedEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    this.userId = '',
    this.message = 'Connected',
    this.syncRequired = false,
    this.conversationsToSync = const [],
  });

  factory ConnectedEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
  ) {
    // Parse conversations_to_sync array
    final rawConvos = json['conversations_to_sync'] as List?;
    final convosToSync = rawConvos?.cast<String>() ?? <String>[];

    return ConnectedEvent(
      type: 'connected',
      timestamp: timestamp,
      brandId: brandId,
      userId: json['user_id'] as String? ?? '',
      message: json['message'] as String? ?? 'Connected',
      syncRequired: json['sync_required'] as bool? ?? false,
      conversationsToSync: convosToSync,
    );
  }
}

/// Pong response to ping
class PongEvent extends ChatEvent {
  final DateTime serverTime;

  PongEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.serverTime,
  });

  factory PongEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
  ) {
    return PongEvent(
      type: 'pong',
      timestamp: timestamp,
      brandId: brandId,
      serverTime: json['server_time'] != null
          ? DateTime.parse(json['server_time'] as String)
          : DateTime.now(),
    );
  }
}

/// Mark read acknowledgment
class MarkReadAckEvent extends ChatEvent {
  final String conversationId;
  final int markedCount;
  final bool success;

  MarkReadAckEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.conversationId,
    required this.markedCount,
    required this.success,
  });

  factory MarkReadAckEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
  ) {
    return MarkReadAckEvent(
      type: 'mark_read_ack',
      timestamp: timestamp,
      brandId: brandId,
      conversationId: json['conversation_id'] as String? ?? '',
      markedCount: json['marked_count'] as int? ?? 0,
      success: json['success'] as bool? ?? false,
    );
  }
}

/// Subscribe acknowledgment
class SubscribeAckEvent extends ChatEvent {
  final List<String> subscribed;
  final bool success;

  SubscribeAckEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.subscribed,
    required this.success,
  });

  factory SubscribeAckEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
  ) {
    return SubscribeAckEvent(
      type: 'subscribe_ack',
      timestamp: timestamp,
      brandId: brandId,
      subscribed: (json['subscribed'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      success: json['success'] as bool? ?? false,
    );
  }
}

/// Error event
class ErrorEvent extends ChatEvent {
  final String code;
  final String message;

  ErrorEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.code,
    required this.message,
  });

  factory ErrorEvent.fromJson(
    Map<String, dynamic> json,
    DateTime timestamp,
    String brandId,
  ) {
    return ErrorEvent(
      type: 'error',
      timestamp: timestamp,
      brandId: brandId,
      code: json['code'] as String? ?? 'UNKNOWN',
      message: json['message'] as String? ?? 'Unknown error',
    );
  }
}

/// Unknown event type
class UnknownEvent extends ChatEvent {
  final Map<String, dynamic> rawData;

  UnknownEvent({
    required super.type,
    required super.timestamp,
    required super.brandId,
    required this.rawData,
  });
}
