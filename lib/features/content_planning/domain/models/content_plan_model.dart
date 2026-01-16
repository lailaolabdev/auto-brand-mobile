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
  
  // Discovery Flow Context (for persona-aware AI prompts)
  final String? personaId;        // personal_brand, product_sales, content_creator, local_business
  final String? userIntro;        // User's self-description
  final String? successGoalId;    // brand_awareness, drive_sales, build_authority, business_growth
  final String? comfortLevelId;   // love_camera, sometimes, behind_scenes
  final String? visualStyleId;    // clean_professional, bold_colorful, etc.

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
    // Discovery Flow Context
    this.personaId,
    this.userIntro,
    this.successGoalId,
    this.comfortLevelId,
    this.visualStyleId,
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
      // Discovery Flow Context (for persona-aware AI prompts)
      if (personaId != null) 'persona_id': personaId,
      if (userIntro != null) 'user_intro': userIntro,
      if (successGoalId != null) 'success_goal_id': successGoalId,
      if (comfortLevelId != null) 'comfort_level_id': comfortLevelId,
      if (visualStyleId != null) 'visual_style_id': visualStyleId,
    };
  }
}
