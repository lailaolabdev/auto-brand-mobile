/// Model representing an instant post session
class InstantPostSession {
  final String id;
  final String brandId;
  final String platform;
  final String userPrompt;
  final String? generatedText;
  final List<String> generatedHashtags;
  final String? imageUrl;
  final String? imageDescription;
  final String? finalText;
  final InstantPostStatus status;
  final String? socialConnectionId;
  final String? externalPostId;
  final String? postUrl;
  final DateTime? publishedAt;
  final String? errorMessage;
  final DateTime createdAt;

  InstantPostSession({
    required this.id,
    required this.brandId,
    required this.platform,
    required this.userPrompt,
    this.generatedText,
    this.generatedHashtags = const [],
    this.imageUrl,
    this.imageDescription,
    this.finalText,
    required this.status,
    this.socialConnectionId,
    this.externalPostId,
    this.postUrl,
    this.publishedAt,
    this.errorMessage,
    required this.createdAt,
  });

  factory InstantPostSession.fromJson(Map<String, dynamic> json) {
    List<String> hashtags = [];
    if (json['generated_hashtags'] != null) {
      if (json['generated_hashtags'] is List) {
        hashtags = List<String>.from(json['generated_hashtags']);
      } else if (json['generated_hashtags'] is String) {
        // Try to parse JSON string
        try {
          final decoded = json['generated_hashtags'] as String;
          if (decoded.startsWith('[')) {
            // It's a JSON array string
            hashtags = List<String>.from(
              (decoded.substring(1, decoded.length - 1))
                  .split(',')
                  .map((s) => s.trim().replaceAll('"', '')),
            );
          }
        } catch (_) {}
      }
    }

    return InstantPostSession(
      id: json['id'] ?? json['session_id'] ?? '',
      brandId: json['brand_id'] ?? '',
      platform: json['platform'] ?? 'facebook',
      userPrompt: json['user_prompt'] ?? '',
      generatedText: json['generated_text'],
      generatedHashtags: hashtags,
      imageUrl: json['image_url'],
      imageDescription: json['image_description'],
      finalText: json['final_text'],
      status: InstantPostStatus.fromString(json['status'] ?? 'generating'),
      socialConnectionId: json['social_connection_id'],
      externalPostId: json['external_post_id'],
      postUrl: json['post_url'],
      publishedAt: json['published_at'] != null
          ? DateTime.parse(json['published_at'])
          : null,
      errorMessage: json['error_message'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  /// Get the display text (final text if edited, otherwise generated text)
  String get displayText => finalText ?? generatedText ?? '';

  /// Check if the session has an image
  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  /// Check if the session is editable
  bool get isEditable => status == InstantPostStatus.ready;

  /// Check if the session can be published
  bool get canPublish => status == InstantPostStatus.ready && hasImage;

  /// Get formatted hashtags string
  String get hashtagsString =>
      generatedHashtags.map((h) => '#$h').join(' ');
}

/// Response from content generation
class GenerateContentResponse {
  final String sessionId;
  final String generatedText;
  final List<String> generatedHashtags;
  final String? imageUrl;
  final List<String> imageUrls; // Support for multiple images
  final String? imageDescription;
  final String status;

  GenerateContentResponse({
    required this.sessionId,
    required this.generatedText,
    required this.generatedHashtags,
    this.imageUrl,
    this.imageUrls = const [],
    this.imageDescription,
    required this.status,
  });

  factory GenerateContentResponse.fromJson(Map<String, dynamic> json) {
    List<String> hashtags = [];
    if (json['generated_hashtags'] != null) {
      if (json['generated_hashtags'] is List) {
        hashtags = List<String>.from(json['generated_hashtags']);
      }
    }

    // Parse image URLs - support both single and multiple
    List<String> imageUrls = [];
    if (json['image_urls'] != null && json['image_urls'] is List) {
      imageUrls = List<String>.from(json['image_urls']);
    } else if (json['image_url'] != null && json['image_url'].toString().isNotEmpty) {
      imageUrls = [json['image_url']];
    }

    return GenerateContentResponse(
      sessionId: json['session_id'] ?? '',
      generatedText: json['generated_text'] ?? '',
      generatedHashtags: hashtags,
      imageUrl: json['image_url'],
      imageUrls: imageUrls,
      imageDescription: json['image_description'],
      status: json['status'] ?? 'ready',
    );
  }
}

/// Response from publishing
class PublishResponse {
  final bool success;
  final String? externalPostId;
  final String? postUrl;
  final String? errorMessage;

  PublishResponse({
    required this.success,
    this.externalPostId,
    this.postUrl,
    this.errorMessage,
  });

  factory PublishResponse.fromJson(Map<String, dynamic> json) {
    return PublishResponse(
      success: json['success'] ?? false,
      externalPostId: json['external_post_id'],
      postUrl: json['post_url'],
      errorMessage: json['error_message'],
    );
  }
}

/// Response from checking social connection
class ConnectionCheckResponse {
  final bool connected;
  final String platform;
  final String? connectionId;
  final String? pageName;
  final bool requiresConnect;
  final String? message;

  ConnectionCheckResponse({
    required this.connected,
    required this.platform,
    this.connectionId,
    this.pageName,
    this.requiresConnect = false,
    this.message,
  });

  factory ConnectionCheckResponse.fromJson(Map<String, dynamic> json) {
    return ConnectionCheckResponse(
      connected: json['connected'] ?? false,
      platform: json['platform'] ?? 'facebook',
      connectionId: json['connection_id'],
      pageName: json['page_name'],
      requiresConnect: json['requires_connect'] ?? false,
      message: json['message'],
    );
  }
}

/// Status of an instant post session
enum InstantPostStatus {
  generating,
  ready,
  publishing,
  published,
  failed;

  static InstantPostStatus fromString(String status) {
    switch (status.toLowerCase()) {
      case 'generating':
        return InstantPostStatus.generating;
      case 'ready':
        return InstantPostStatus.ready;
      case 'publishing':
        return InstantPostStatus.publishing;
      case 'published':
        return InstantPostStatus.published;
      case 'failed':
        return InstantPostStatus.failed;
      default:
        return InstantPostStatus.generating;
    }
  }

  String get displayName {
    switch (this) {
      case InstantPostStatus.generating:
        return 'Generating...';
      case InstantPostStatus.ready:
        return 'Ready';
      case InstantPostStatus.publishing:
        return 'Publishing...';
      case InstantPostStatus.published:
        return 'Published';
      case InstantPostStatus.failed:
        return 'Failed';
    }
  }
}

