import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/models/post_model.dart';

class PostReviewRepository {
  final Dio _dio = DioClient().dio;

  /// Fetch all posts for a content plan with approval stats
  Future<PostsReviewResponse> getPostsForPlan(String planId) async {
    try {
      final response = await _dio.get('/posts', queryParameters: {
        'content_plan_id': planId,
      });

      final data = response.data['data'] as List? ?? [];
      final posts = data.map((json) => Post.fromJson(json)).toList();
      
      // Calculate stats from posts
      int approved = 0;
      int pending = 0;
      int regenerating = 0;
      
      for (final post in posts) {
        switch (post.approvalStatus) {
          case 'approved':
            approved++;
            break;
          case 'pending':
            pending++;
            break;
          case 'regenerating':
            regenerating++;
            break;
        }
      }

      return PostsReviewResponse(
        posts: posts,
        stats: PostsReviewStats(
          total: posts.length,
          approved: approved,
          pending: pending,
          regenerating: regenerating,
          allApproved: approved == posts.length && posts.isNotEmpty,
        ),
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to fetch posts');
    }
  }

  /// Approve a single post
  Future<ApprovePostResponse> approvePost(String postId) async {
    try {
      final response = await _dio.patch('/posts/$postId/approve');
      return ApprovePostResponse(
        success: response.data['success'] ?? false,
        message: response.data['message'] ?? 'Post approved',
        post: Post.fromJson(response.data['post']),
        allApproved: response.data['all_approved'] ?? false,
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to approve post');
    }
  }

  /// Regenerate a post with user feedback
  Future<RegeneratePostResponse> regeneratePost(
    String postId, {
    required String feedback,
    bool regenerateText = true,
    bool regenerateImage = false,
  }) async {
    try {
      final response = await _dio.post('/posts/$postId/regenerate', data: {
        'feedback': feedback,
        'regenerate_text': regenerateText,
        'regenerate_image': regenerateImage,
      });
      return RegeneratePostResponse(
        success: response.data['success'] ?? false,
        message: response.data['message'] ?? 'Content regenerated',
        post: Post.fromJson(response.data['post']),
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to regenerate post');
    }
  }

  /// Approve all pending posts in a plan
  Future<BulkApproveResponse> approveAllPosts(List<String> postIds) async {
    try {
      final response = await _dio.post('/posts/bulk-approve', data: {
        'post_ids': postIds,
      });
      return BulkApproveResponse(
        success: response.data['success'] ?? [],
        failed: response.data['failed'] ?? [],
        total: response.data['total'] ?? 0,
        approved: response.data['approved'] ?? 0,
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to approve posts');
    }
  }

  /// Get regeneration history for a post
  Future<RegenerationHistory> getRegenerationHistory(String postId) async {
    try {
      final response = await _dio.get('/posts/$postId/regeneration-history');
      return RegenerationHistory(
        postId: response.data['post_id'],
        regenerateCount: response.data['regenerate_count'] ?? 0,
        history: (response.data['history'] as List? ?? [])
            .map((json) => RegenerationEntry.fromJson(json))
            .toList(),
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to fetch history');
    }
  }

  /// Publish a post immediately (bypass schedule)
  Future<PublishNowResponse> publishNow(String postId) async {
    try {
      final response = await _dio.post('/posts/$postId/publish-now');
      return PublishNowResponse(
        success: true,
        message: response.data['message'] ?? 'Post published successfully',
        post: Post.fromJson(response.data['post']),
        externalPostId: response.data['external_post_id'],
        platform: response.data['platform'],
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to publish post');
    }
  }

  /// Retry image generation for a post with failed image
  /// This is used when AI image generation failed but text succeeded
  Future<RetryImageResponse> retryImageGeneration(String postId) async {
    try {
      final response = await _dio.post('/posts/$postId/retry-image');
      return RetryImageResponse(
        success: response.data['success'] ?? false,
        message: response.data['message'] ?? 'Image generated',
        imageUrl: response.data['image_url'],
        post: Post.fromJson(response.data['post']),
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? e.response?.data?['details'] ?? 'Failed to generate image');
    }
  }

  // ============================================================================
  // CHAT-BASED REGENERATION API
  // ============================================================================

  /// Get chat history and quick actions for a post
  Future<ChatHistoryResponse> getChatHistory(String postId) async {
    try {
      final response = await _dio.get('/posts/$postId/chat');
      
      final conversations = (response.data['conversations'] as List? ?? [])
          .map((json) => ChatConversation.fromJson(json))
          .toList();
      
      final quickActions = (response.data['quick_actions'] as List? ?? [])
          .map((json) => QuickActionItem.fromJson(json))
          .toList();
      
      return ChatHistoryResponse(
        post: Post.fromJson(response.data['post']),
        conversations: conversations,
        quickActions: quickActions,
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to fetch chat history');
    }
  }

  /// Send a chat message to regenerate content (sync - legacy)
  Future<SendChatMessageResponse> sendChatMessage(
    String postId, 
    String message,
  ) async {
    try {
      final response = await _dio.post('/posts/$postId/chat', data: {
        'message': message,
      });

      final conversation = response.data['conversation'];
      
      return SendChatMessageResponse(
        userMessage: ChatConversation.fromJson(conversation['user_message']),
        aiResponse: ChatConversation.fromJson(conversation['ai_response']),
        post: Post.fromJson(response.data['post']),
        textChanged: response.data['changes']?['text_changed'] ?? false,
        imageChanged: response.data['changes']?['image_changed'] ?? false,
        processingTimeMs: response.data['processing_time_ms'] ?? 0,
      );
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to send message');
    }
  }

  /// Send a chat message asynchronously (returns job immediately)
  /// Progress updates will be received via WebSocket
  Future<SendChatMessageAsyncResponse> sendChatMessageAsync(
    String postId,
    String message, {
    String? quickAction,
    List<String>? referenceImages,
  }) async {
    try {
      final response = await _dio.post('/posts/$postId/chat/async', data: {
        'message': message,
        if (quickAction != null) 'quick_action': quickAction,
        if (referenceImages != null && referenceImages.isNotEmpty) 
          'reference_images': referenceImages,
      });

      return SendChatMessageAsyncResponse(
        message: response.data['message'] ?? 'Generation started',
        jobId: response.data['job']?['id'] ?? '',
        jobStatus: response.data['job']?['status'] ?? 'queued',
        userMessage: response.data['user_message'] != null
            ? ChatConversation.fromJson(response.data['user_message'])
            : null,
        changesPlanned: ChangesPlan(
          textChange: response.data['changes_planned']?['text_change'] ?? false,
          imageChange: response.data['changes_planned']?['image_change'] ?? false,
        ),
      );
    } on DioException catch (e) {
      // Handle conflict (job already running)
      if (e.response?.statusCode == 409) {
        throw JobAlreadyRunningException(
          e.response?.data?['job_id'] ?? '',
          e.response?.data?['error'] ?? 'A job is already running',
        );
      }
      throw Exception(e.response?.data?['error'] ?? 'Failed to start generation');
    }
  }

  /// Clear chat history for a post
  Future<void> clearChatHistory(String postId) async {
    try {
      await _dio.delete('/posts/$postId/chat');
    } on DioException catch (e) {
      throw Exception(e.response?.data?['error'] ?? 'Failed to clear chat');
    }
  }
}

// Response models

class PostsReviewResponse {
  final List<Post> posts;
  final PostsReviewStats stats;

  PostsReviewResponse({
    required this.posts,
    required this.stats,
  });
}

class ApprovePostResponse {
  final bool success;
  final String message;
  final Post post;
  final bool allApproved;

  ApprovePostResponse({
    required this.success,
    required this.message,
    required this.post,
    required this.allApproved,
  });
}

class RegeneratePostResponse {
  final bool success;
  final String message;
  final Post post;

  RegeneratePostResponse({
    required this.success,
    required this.message,
    required this.post,
  });
}

class BulkApproveResponse {
  final List<String> success;
  final List<String> failed;
  final int total;
  final int approved;

  BulkApproveResponse({
    required this.success,
    required this.failed,
    required this.total,
    required this.approved,
  });
}

class RegenerationHistory {
  final String postId;
  final int regenerateCount;
  final List<RegenerationEntry> history;

  RegenerationHistory({
    required this.postId,
    required this.regenerateCount,
    required this.history,
  });
}

class RegenerationEntry {
  final String id;
  final String feedback;
  final String previousCaption;
  final String newCaption;
  final DateTime regeneratedAt;

  RegenerationEntry({
    required this.id,
    required this.feedback,
    required this.previousCaption,
    required this.newCaption,
    required this.regeneratedAt,
  });

  factory RegenerationEntry.fromJson(Map<String, dynamic> json) {
    return RegenerationEntry(
      id: json['id'] ?? '',
      feedback: json['feedback'] ?? '',
      previousCaption: json['previous_caption'] ?? '',
      newCaption: json['new_caption'] ?? '',
      regeneratedAt: DateTime.parse(json['regenerated_at'] ?? json['created_at']),
    );
  }
}

class PublishNowResponse {
  final bool success;
  final String message;
  final Post post;
  final String? externalPostId;
  final String? platform;

  PublishNowResponse({
    required this.success,
    required this.message,
    required this.post,
    this.externalPostId,
    this.platform,
  });
}

/// Response for retry image generation
class RetryImageResponse {
  final bool success;
  final String message;
  final String? imageUrl;
  final Post post;

  RetryImageResponse({
    required this.success,
    required this.message,
    this.imageUrl,
    required this.post,
  });
}

// ============================================================================
// CHAT-BASED REGENERATION MODELS
// ============================================================================

/// Upload status for optimistic UI
enum MessageUploadStatus {
  pending,    // Just created, not sent yet
  uploading,  // Images being uploaded
  sending,    // Message being sent to server
  sent,       // Successfully sent
  failed,     // Upload or send failed
}

/// A single conversation message in the chat
class ChatConversation {
  final String id;
  final String postId;
  final String role; // user, assistant
  final String message;
  final String? conversationType;
  final String? generatedCaption;
  final String? generatedImageUrl;
  final String? quickAction;
  final int? processingTimeMs;
  final DateTime createdAt;
  final List<String>? referenceImages; // Remote URLs (after upload)
  
  // Optimistic UI support (WhatsApp-like instant display)
  final List<String>? localImagePaths; // Local file paths for instant preview
  final MessageUploadStatus uploadStatus;
  final String? uploadError; // Error message if upload failed

  ChatConversation({
    required this.id,
    required this.postId,
    required this.role,
    required this.message,
    this.conversationType,
    this.generatedCaption,
    this.generatedImageUrl,
    this.quickAction,
    this.processingTimeMs,
    required this.createdAt,
    this.referenceImages,
    this.localImagePaths,
    this.uploadStatus = MessageUploadStatus.sent, // Default to sent for server messages
    this.uploadError,
  });

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    return ChatConversation(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      role: json['role'] as String,
      message: json['message'] as String,
      conversationType: json['conversation_type'] as String?,
      generatedCaption: json['generated_caption'] as String?,
      generatedImageUrl: json['generated_image_url'] as String?,
      quickAction: json['quick_action'] as String?,
      processingTimeMs: json['processing_time_ms'] as int?,
      createdAt: DateTime.parse(json['created_at'] as String),
      referenceImages: json['reference_images'] != null 
          ? List<String>.from(json['reference_images'] as List)
          : null,
      uploadStatus: MessageUploadStatus.sent, // Server messages are always "sent"
    );
  }
  
  /// Create a copy with updated fields (for optimistic UI updates)
  ChatConversation copyWith({
    String? id,
    String? postId,
    String? role,
    String? message,
    String? conversationType,
    String? generatedCaption,
    String? generatedImageUrl,
    String? quickAction,
    int? processingTimeMs,
    DateTime? createdAt,
    List<String>? referenceImages,
    List<String>? localImagePaths,
    MessageUploadStatus? uploadStatus,
    String? uploadError,
  }) {
    return ChatConversation(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      role: role ?? this.role,
      message: message ?? this.message,
      conversationType: conversationType ?? this.conversationType,
      generatedCaption: generatedCaption ?? this.generatedCaption,
      generatedImageUrl: generatedImageUrl ?? this.generatedImageUrl,
      quickAction: quickAction ?? this.quickAction,
      processingTimeMs: processingTimeMs ?? this.processingTimeMs,
      createdAt: createdAt ?? this.createdAt,
      referenceImages: referenceImages ?? this.referenceImages,
      localImagePaths: localImagePaths ?? this.localImagePaths,
      uploadStatus: uploadStatus ?? this.uploadStatus,
      uploadError: uploadError ?? this.uploadError,
    );
  }

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';
  bool get hasGeneratedContent =>
      generatedCaption != null || generatedImageUrl != null;
  bool get hasReferenceImages =>
      referenceImages != null && referenceImages!.isNotEmpty;
  bool get hasLocalImages =>
      localImagePaths != null && localImagePaths!.isNotEmpty;
  bool get hasAnyImages => hasReferenceImages || hasLocalImages;
  bool get isUploading => uploadStatus == MessageUploadStatus.uploading;
  bool get isSending => uploadStatus == MessageUploadStatus.sending;
  bool get isFailed => uploadStatus == MessageUploadStatus.failed;
  bool get isPending => uploadStatus == MessageUploadStatus.pending;
}

/// Quick action button item
class QuickActionItem {
  final String id;
  final String label;
  final String labelLao;
  final String icon;
  final String promptHint;
  final bool affectsText;
  final bool affectsImage;

  QuickActionItem({
    required this.id,
    required this.label,
    required this.labelLao,
    required this.icon,
    required this.promptHint,
    required this.affectsText,
    required this.affectsImage,
  });

  factory QuickActionItem.fromJson(Map<String, dynamic> json) {
    return QuickActionItem(
      id: json['id'] as String,
      label: json['label'] as String,
      labelLao: json['label_lao'] as String,
      icon: json['icon'] as String,
      promptHint: json['prompt_hint'] as String,
      affectsText: json['affects_text'] as bool,
      affectsImage: json['affects_image'] as bool,
    );
  }
}

/// Response for getting chat history
class ChatHistoryResponse {
  final Post post;
  final List<ChatConversation> conversations;
  final List<QuickActionItem> quickActions;

  ChatHistoryResponse({
    required this.post,
    required this.conversations,
    required this.quickActions,
  });
}

/// Response for sending a chat message (sync)
class SendChatMessageResponse {
  final ChatConversation userMessage;
  final ChatConversation aiResponse;
  final Post post;
  final bool textChanged;
  final bool imageChanged;
  final int processingTimeMs;

  SendChatMessageResponse({
    required this.userMessage,
    required this.aiResponse,
    required this.post,
    required this.textChanged,
    required this.imageChanged,
    required this.processingTimeMs,
  });
}

/// Response for sending a chat message asynchronously
class SendChatMessageAsyncResponse {
  final String message;
  final String jobId;
  final String jobStatus;
  final ChatConversation? userMessage;
  final ChangesPlan changesPlanned;

  SendChatMessageAsyncResponse({
    required this.message,
    required this.jobId,
    required this.jobStatus,
    this.userMessage,
    required this.changesPlanned,
  });
}

/// Changes that will be made by the job
class ChangesPlan {
  final bool textChange;
  final bool imageChange;

  ChangesPlan({
    required this.textChange,
    required this.imageChange,
  });
}

/// Exception when a job is already running for the resource
class JobAlreadyRunningException implements Exception {
  final String jobId;
  final String message;
  
  JobAlreadyRunningException(this.jobId, this.message);
  
  @override
  String toString() => message;
}
