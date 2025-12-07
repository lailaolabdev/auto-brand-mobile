import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

/// Repository for chat-related REST API calls
class ChatRepository {
  final Dio _dio = DioClient().dio;

  /// Mark all messages in a conversation as read
  /// POST /conversations/:id/read
  Future<void> markConversationAsRead(String conversationId) async {
    try {
      await _dio.post('/conversations/$conversationId/read');
      print('ChatRepository: Marked conversation $conversationId as read');
    } on DioException catch (e) {
      print('ChatRepository: Error marking as read - ${e.message}');
      rethrow;
    }
  }

  /// Mark specific messages as read
  /// POST /conversations/:id/messages/read
  Future<void> markMessagesAsRead(
    String conversationId,
    List<String> messageIds,
  ) async {
    try {
      await _dio.post(
        '/conversations/$conversationId/messages/read',
        data: {'message_ids': messageIds},
      );
      print('ChatRepository: Marked ${messageIds.length} messages as read');
    } on DioException catch (e) {
      print('ChatRepository: Error marking messages as read - ${e.message}');
      rethrow;
    }
  }

  /// Get unread summary for badge display
  /// GET /conversations/unread-summary
  Future<Map<String, dynamic>> getUnreadSummary() async {
    try {
      final response = await _dio.get('/conversations/unread-summary');
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      print('ChatRepository: Error getting unread summary - ${e.message}');
      // Return empty summary on error
      if (e.response?.statusCode == 404) {
        return {
          'total_unread': 0,
          'conversations_with_unread': 0,
          'by_platform': {},
        };
      }
      rethrow;
    }
  }

  /// Send read receipt to customer (shows "Seen ✓✓" on Messenger)
  /// POST /conversations/:id/send-read-receipt
  Future<void> sendReadReceipt(String conversationId) async {
    try {
      await _dio.post('/conversations/$conversationId/send-read-receipt');
      print('ChatRepository: Sent read receipt to customer');
    } on DioException catch (e) {
      print('ChatRepository: Error sending read receipt - ${e.message}');
      // Don't rethrow - this is a nice-to-have feature
    }
  }

  /// Send typing indicator to customer
  /// POST /conversations/:id/typing
  Future<void> sendTypingIndicator(
    String conversationId, {
    required bool isTyping,
  }) async {
    try {
      await _dio.post(
        '/conversations/$conversationId/typing',
        data: {'is_typing': isTyping},
      );
    } on DioException catch (e) {
      print('ChatRepository: Error sending typing indicator - ${e.message}');
      // Don't rethrow - this is a nice-to-have feature
    }
  }
}

/// Provider for ChatRepository
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

/// Provider to fetch initial unread summary
final unreadSummaryProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repository = ref.read(chatRepositoryProvider);
  return repository.getUnreadSummary();
});
