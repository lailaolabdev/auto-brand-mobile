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

