class ContentPlan {
  final String? planId;
  final List<String> selectedProductIds; // NEW: Selected products for content
  final List<String> goals;
  final List<String> themes;
  final String targetAudience;
  final List<String> postingTimes;
  final String duration;
  final int postsCount;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? status;

  ContentPlan({
    this.planId,
    this.selectedProductIds = const [],
    required this.goals,
    required this.themes,
    required this.targetAudience,
    required this.postingTimes,
    required this.duration,
    required this.postsCount,
    this.startDate,
    this.endDate,
    this.status,
  });

  factory ContentPlan.fromJson(Map<String, dynamic> json) {
    return ContentPlan(
      planId: json['plan_id'],
      selectedProductIds: List<String>.from(json['selected_product_ids'] ?? []),
      goals: List<String>.from(json['goals'] ?? []),
      themes: List<String>.from(json['content_themes'] ?? []),
      targetAudience: json['target_audience'] ?? '',
      postingTimes: List<String>.from(json['posting_times'] ?? []),
      duration: json['duration'] ?? '7_days',
      postsCount: json['posts_count'] ?? 0,
      startDate: json['start_date'] != null
          ? DateTime.parse(json['start_date'])
          : null,
      endDate:
          json['end_date'] != null ? DateTime.parse(json['end_date']) : null,
      status: json['status'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (planId != null) 'plan_id': planId,
      if (selectedProductIds.isNotEmpty) 'selected_product_ids': selectedProductIds,
      'goals': goals,
      'content_themes': themes,
      'target_audience': targetAudience,
      'posting_times': postingTimes,
      'duration': duration,
      'posts_count': postsCount,
      if (startDate != null) 'start_date': startDate!.toIso8601String(),
      if (endDate != null) 'end_date': endDate!.toIso8601String(),
      if (status != null) 'status': status,
    };
  }
}
