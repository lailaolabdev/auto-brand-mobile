/// Models for social media page connections

/// Represents a Facebook Page available for connection
class FacebookPage {
  final String pageId;
  final String name;
  final String? category;
  final String? pictureUrl;
  final int followersCount;
  final bool isConnected;
  final InstagramAccount? instagramAccount;

  FacebookPage({
    required this.pageId,
    required this.name,
    this.category,
    this.pictureUrl,
    this.followersCount = 0,
    this.isConnected = false,
    this.instagramAccount,
  });

  factory FacebookPage.fromJson(Map<String, dynamic> json) {
    return FacebookPage(
      pageId: json['page_id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unknown Page',
      category: json['category'] as String?,
      pictureUrl: json['picture_url'] as String?,
      followersCount: json['followers_count'] as int? ?? 0,
      isConnected: json['is_connected'] as bool? ?? false,
      instagramAccount: json['instagram_account'] != null
          ? InstagramAccount.fromJson(json['instagram_account'])
          : null,
    );
  }

  bool get hasInstagram => instagramAccount != null;
}

/// Represents an Instagram Business Account linked to a Facebook Page
class InstagramAccount {
  final String instagramId;
  final String username;
  final String? profilePictureUrl;
  final int followersCount;
  final bool isConnected;

  InstagramAccount({
    required this.instagramId,
    required this.username,
    this.profilePictureUrl,
    this.followersCount = 0,
    this.isConnected = false,
  });

  factory InstagramAccount.fromJson(Map<String, dynamic> json) {
    return InstagramAccount(
      instagramId: json['instagram_id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      profilePictureUrl: json['profile_picture_url'] as String?,
      followersCount: json['followers_count'] as int? ?? 0,
      isConnected: json['is_connected'] as bool? ?? false,
    );
  }
}

/// Represents a connected social media page
class PageConnection {
  final String connectionId;
  final String platform; // 'facebook' or 'instagram'
  final String pageId;
  final String pageName;
  final String? pictureUrl;
  final String? category;
  final int? followersCount;
  final String status; // 'connected', 'token_expired', 'error'
  final bool aiEnabled;
  final bool autoPostEnabled;
  final DateTime? connectedAt;
  final DateTime? lastActivityAt;
  final String? linkedFacebookPageId; // For Instagram
  final PageStats? stats;

  PageConnection({
    required this.connectionId,
    required this.platform,
    required this.pageId,
    required this.pageName,
    this.pictureUrl,
    this.category,
    this.followersCount,
    this.status = 'connected',
    this.aiEnabled = true,
    this.autoPostEnabled = true,
    this.connectedAt,
    this.lastActivityAt,
    this.linkedFacebookPageId,
    this.stats,
  });

  factory PageConnection.fromJson(Map<String, dynamic> json) {
    return PageConnection(
      connectionId:
          json['connection_id'] as String? ?? json['id'] as String? ?? '',
      platform: json['platform'] as String? ?? 'facebook',
      pageId: json['page_id'] as String? ?? '',
      pageName: json['page_name'] as String? ?? 'Unknown',
      pictureUrl: json['picture_url'] as String?,
      category: json['category'] as String?,
      followersCount: json['followers_count'] as int?,
      status: json['status'] as String? ?? 'connected',
      aiEnabled: json['ai_enabled'] as bool? ?? true,
      autoPostEnabled: json['auto_post_enabled'] as bool? ?? true,
      connectedAt: json['connected_at'] != null
          ? DateTime.tryParse(json['connected_at'] as String)
          : null,
      lastActivityAt: json['last_activity_at'] != null
          ? DateTime.tryParse(json['last_activity_at'] as String)
          : null,
      linkedFacebookPageId: json['linked_facebook_page_id'] as String?,
      stats: json['stats'] != null ? PageStats.fromJson(json['stats']) : null,
    );
  }

  bool get isConnected => status == 'connected';
  bool get isExpired => status == 'token_expired';
  bool get hasError => status == 'error';
  bool get isFacebook => platform == 'facebook';
  bool get isInstagram => platform == 'instagram';
}

/// Statistics for a connected page
class PageStats {
  final int messagesToday;
  final int postsScheduled;
  final int ordersFromChat;

  PageStats({
    this.messagesToday = 0,
    this.postsScheduled = 0,
    this.ordersFromChat = 0,
  });

  factory PageStats.fromJson(Map<String, dynamic> json) {
    return PageStats(
      messagesToday: json['messages_today'] as int? ?? 0,
      postsScheduled: json['posts_scheduled'] as int? ?? 0,
      ordersFromChat: json['orders_from_chat'] as int? ?? 0,
    );
  }
}

/// Request model for connecting pages
class ConnectPagesRequest {
  final String accessToken;
  final List<PageToConnect> pages;

  ConnectPagesRequest({
    required this.accessToken,
    required this.pages,
  });

  Map<String, dynamic> toJson() {
    return {
      'access_token': accessToken,
      'pages': pages.map((p) => p.toJson()).toList(),
    };
  }
}

class PageToConnect {
  final String pageId;
  final bool connectInstagram;

  PageToConnect({
    required this.pageId,
    this.connectInstagram = true,
  });

  Map<String, dynamic> toJson() {
    return {
      'page_id': pageId,
      'connect_instagram': connectInstagram,
    };
  }
}
