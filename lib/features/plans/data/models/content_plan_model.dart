class ContentPlanModel {
  final String id;
  final String brandId;
  final String userId;
  final String name;
  final String status; // active, completed, draft, failed
  final int postsCount;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Metadata from wizard
  final List<String> goals;
  final List<String> contentThemes;
  final String targetAudience;
  final List<String> postingTimes;
  final String duration; // 7_days, 1_month, 3_months, 6_months

  // Optional: Content mix breakdown
  final Map<String, int>? contentMix;

  ContentPlanModel({
    required this.id,
    required this.brandId,
    required this.userId,
    required this.name,
    required this.status,
    required this.postsCount,
    required this.startDate,
    required this.endDate,
    required this.createdAt,
    required this.updatedAt,
    required this.goals,
    required this.contentThemes,
    required this.targetAudience,
    required this.postingTimes,
    required this.duration,
    this.contentMix,
  });

  // Parse from API response
  factory ContentPlanModel.fromJson(Map<String, dynamic> json) {
    // Helper to safely parse dates
    DateTime parseDate(dynamic value, DateTime fallback) {
      if (value == null) return fallback;
      try {
        return DateTime.parse(value.toString());
      } catch (e) {
        return fallback;
      }
    }

    // Helper to safely parse content mix
    Map<String, int>? parseContentMix(dynamic value) {
      if (value == null) return null;
      try {
        if (value is Map) {
          return Map<String, int>.from(
            value.map((k, v) => MapEntry(k.toString(), (v as num).toInt())),
          );
        }
        return null;
      } catch (e) {
        return null;
      }
    }

    final now = DateTime.now();

    return ContentPlanModel(
      id: json['id']?.toString() ?? '',
      brandId: json['brand_id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      name: _generatePlanName(json),
      status: json['status']?.toString() ?? 'active',
      postsCount: (json['posts_count'] as num?)?.toInt() ?? 0,
      startDate: parseDate(json['start_date'], now),
      endDate: parseDate(json['end_date'], now.add(const Duration(days: 7))),
      createdAt: parseDate(json['created_at'], now),
      updatedAt: parseDate(json['updated_at'], now),
      goals: List<String>.from(json['goals'] ?? []),
      contentThemes: List<String>.from(json['content_themes'] ?? []),
      targetAudience: json['target_audience']?.toString() ?? '',
      postingTimes: List<String>.from(json['posting_times'] ?? []),
      duration: json['duration']?.toString() ?? '7_days',
      contentMix: parseContentMix(json['content_mix']),
    );
  }

  // Generate user-friendly plan name from metadata
  static String _generatePlanName(Map<String, dynamic> json) {
    // Try to get a custom name first
    if (json['name'] != null && json['name'].toString().isNotEmpty) {
      return json['name'].toString();
    }

    // Generate from duration and date
    final duration = json['duration']?.toString() ?? '7_days';
    
    DateTime startDate;
    try {
      startDate = DateTime.parse(json['start_date'].toString());
    } catch (e) {
      startDate = DateTime.now();
    }

    final monthName = _getMonthName(startDate.month);
    final year = startDate.year;

    switch (duration) {
      case '1_day':
        return '1-Day Plan • $monthName $year';
      case '3_days':
        return '3-Day Plan • $monthName $year';
      case '7_days':
        return '7-Day Plan • $monthName $year';
      case '1_month':
        return '$monthName Campaign';
      case '3_months':
        return 'Q${_getQuarter(startDate.month)} $year Plan';
      case '6_months':
        return '$year H${startDate.month <= 6 ? '1' : '2'} Strategy';
      default:
        return '$monthName Plan';
    }
  }

  static String _getMonthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1];
  }

  static int _getQuarter(int month) {
    return ((month - 1) ~/ 3) + 1;
  }

  // Convert to JSON for API requests
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'brand_id': brandId,
      'user_id': userId,
      'name': name,
      'status': status,
      'posts_count': postsCount,
      'start_date': startDate.toIso8601String(),
      'end_date': endDate.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'goals': goals,
      'content_themes': contentThemes,
      'target_audience': targetAudience,
      'posting_times': postingTimes,
      'duration': duration,
      if (contentMix != null) 'content_mix': contentMix,
    };
  }

  // Calculated properties
  bool get isActive => status == 'active' || status == 'completed';
  bool get isCompleted => status == 'completed';
  bool get isDraft => status == 'draft';
  bool get isFailed => status == 'failed';

  String get statusIcon {
    switch (status) {
      case 'active':
      case 'completed':
        return '🟢';
      case 'draft':
        return '🟡';
      case 'failed':
        return '🔴';
      default:
        return '⚪';
    }
  }

  String get statusLabel {
    switch (status.toLowerCase()) {
      case 'active':
        return 'Active';
      case 'completed':
        return 'Completed';
      case 'draft':
        return 'Draft';
      case 'failed':
        return 'Failed';
      case 'queued':
        return 'Queued';
      case 'processing':
        return 'Generating';
      case 'pending':
        return 'Pending';
      default:
        // Capitalize first letter instead of showing "Unknown"
        if (status.isNotEmpty) {
          return status[0].toUpperCase() + status.substring(1);
        }
        return 'Active';
    }
  }

  String get durationLabel {
    switch (duration) {
      case '1_day':
        return '1 Day';
      case '3_days':
        return '3 Days';
      case '7_days':
        return '7 Days';
      case '14_days':
        return '2 Weeks';
      case '1_month':
        return '1 Month';
      case '3_months':
        return '3 Months';
      case '6_months':
        return '6 Months';
      default:
        // Try to format unknown durations nicely (e.g., "5_days" -> "5 Days")
        return duration
            .replaceAll('_', ' ')
            .split(' ')
            .map((word) => word.isNotEmpty ? word[0].toUpperCase() + word.substring(1) : word)
            .join(' ');
    }
  }
  
  /// Get emoji icon for goal
  static String getGoalEmoji(String goal) {
    switch (goal.toLowerCase()) {
      case 'drive_sales':
      case 'sales':
        return '💰';
      case 'increase_awareness':
      case 'brand_awareness':
        return '📢';
      case 'engagement':
      case 'boost_engagement':
        return '💬';
      case 'education':
      case 'educate':
        return '📚';
      case 'promotion':
      case 'promotions':
        return '🎯';
      case 'loyalty':
      case 'build_loyalty':
        return '❤️';
      case 'traffic':
      case 'drive_traffic':
        return '🔗';
      default:
        return '✨';
    }
  }
  
  /// Get formatted goal with emoji
  List<String> get goalTitlesWithEmoji {
    return goals.map((g) => '${getGoalEmoji(g)} ${_formatGoalTitle(g)}').toList();
  }

  int get durationInDays {
    return endDate.difference(startDate).inDays;
  }

  // Format dates for display
  String get dateRange {
    final startStr =
        '${_getMonthName(startDate.month).substring(0, 3)} ${startDate.day}';
    final endStr =
        '${_getMonthName(endDate.month).substring(0, 3)} ${endDate.day}, ${endDate.year}';
    return '$startStr - $endStr';
  }

  // Check if plan is still ongoing
  bool get isOngoing {
    final now = DateTime.now();
    return now.isAfter(startDate) && now.isBefore(endDate);
  }

  // Check if plan is upcoming
  bool get isUpcoming {
    return DateTime.now().isBefore(startDate);
  }

  // Check if plan is past
  bool get isPast {
    return DateTime.now().isAfter(endDate);
  }

  // Get goal titles
  List<String> get goalTitles {
    return goals.map((g) => _formatGoalTitle(g)).toList();
  }

  static String _formatGoalTitle(String goal) {
    return goal
        .split('_')
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  // Get theme titles
  List<String> get themeTitles {
    return contentThemes.map((t) => _formatThemeTitle(t)).toList();
  }

  static String _formatThemeTitle(String theme) {
    return theme
        .split('_')
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  // Copy with method for updates
  ContentPlanModel copyWith({
    String? id,
    String? brandId,
    String? userId,
    String? name,
    String? status,
    int? postsCount,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? goals,
    List<String>? contentThemes,
    String? targetAudience,
    List<String>? postingTimes,
    String? duration,
    Map<String, int>? contentMix,
  }) {
    return ContentPlanModel(
      id: id ?? this.id,
      brandId: brandId ?? this.brandId,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      status: status ?? this.status,
      postsCount: postsCount ?? this.postsCount,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      goals: goals ?? this.goals,
      contentThemes: contentThemes ?? this.contentThemes,
      targetAudience: targetAudience ?? this.targetAudience,
      postingTimes: postingTimes ?? this.postingTimes,
      duration: duration ?? this.duration,
      contentMix: contentMix ?? this.contentMix,
    );
  }
}
