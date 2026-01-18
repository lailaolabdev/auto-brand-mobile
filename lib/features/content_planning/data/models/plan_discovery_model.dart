import 'package:flutter/foundation.dart';

/// Persona option - "Who are you?"
/// Supports 2-step selection: Top-level (Personal/Business) -> Specific sub-persona
@immutable
class PlanPersona {
  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final String? description;
  final String? exampleIntro;
  final List<String> contentFocus;
  final int sortOrder;
  final bool isActive;
  // New fields for 2-step selection
  final String? personaType;    // "personal" or "business"
  final bool isTopLevel;        // true for Personal/Business top categories
  final String? parentId;       // parent persona id (null for top-level)
  final String? iconUrl;        // optional icon URL
  final List<PlanPersona> subPersonas; // sub-personas (for top-level personas)

  const PlanPersona({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.description,
    this.exampleIntro,
    this.contentFocus = const [],
    this.sortOrder = 0,
    this.isActive = true,
    this.personaType,
    this.isTopLevel = false,
    this.parentId,
    this.iconUrl,
    this.subPersonas = const [],
  });

  factory PlanPersona.fromJson(Map<String, dynamic> json) {
    return PlanPersona(
      id: json['id'] as String,
      emoji: json['emoji'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      description: json['description'] as String?,
      exampleIntro: json['example_intro'] as String?,
      contentFocus: (json['content_focus'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      personaType: json['persona_type'] as String?,
      isTopLevel: json['is_top_level'] as bool? ?? false,
      parentId: json['parent_id'] as String?,
      iconUrl: json['icon_url'] as String?,
      subPersonas: (json['sub_personas'] as List<dynamic>?)
              ?.map((e) => PlanPersona.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
  
  /// Check if this is a "Personal" type persona
  bool get isPersonalType => personaType == 'personal';
  
  /// Check if this is a "Business" type persona
  bool get isBusinessType => personaType == 'business';
}

/// Success goal option - "What would success look like?"
@immutable
class PlanSuccessGoal {
  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final String? description;
  final String? recommendedFrequency;
  final Map<String, dynamic>? recommendedContentMix;
  final int sortOrder;
  final bool isActive;

  const PlanSuccessGoal({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.description,
    this.recommendedFrequency,
    this.recommendedContentMix,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory PlanSuccessGoal.fromJson(Map<String, dynamic> json) {
    return PlanSuccessGoal(
      id: json['id'] as String,
      emoji: json['emoji'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      description: json['description'] as String?,
      recommendedFrequency: json['recommended_frequency'] as String?,
      recommendedContentMix: json['recommended_content_mix'] as Map<String, dynamic>?,
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

/// Comfort level option - "How comfortable are you on camera?"
@immutable
class PlanComfortLevel {
  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final String? imageStyleHint;
  final String? contentStyleHint;
  final int sortOrder;
  final bool isActive;

  const PlanComfortLevel({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.imageStyleHint,
    this.contentStyleHint,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory PlanComfortLevel.fromJson(Map<String, dynamic> json) {
    return PlanComfortLevel(
      id: json['id'] as String,
      emoji: json['emoji'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      imageStyleHint: json['image_style_hint'] as String?,
      contentStyleHint: json['content_style_hint'] as String?,
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

/// Visual style option - "Which visual style feels like you?"
@immutable
class PlanVisualStyle {
  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final String? previewImageUrl;
  final List<String> colorPalette;
  final String? imagePromptHints;
  final String? fontStyle;
  final int sortOrder;
  final bool isActive;

  const PlanVisualStyle({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.previewImageUrl,
    this.colorPalette = const [],
    this.imagePromptHints,
    this.fontStyle,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory PlanVisualStyle.fromJson(Map<String, dynamic> json) {
    return PlanVisualStyle(
      id: json['id'] as String,
      emoji: json['emoji'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      previewImageUrl: json['preview_image_url'] as String?,
      colorPalette: (json['color_palette'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      imagePromptHints: json['image_prompt_hints'] as String?,
      fontStyle: json['font_style'] as String?,
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

/// Posting schedule option
@immutable
class PlanPostingSchedule {
  final String id;
  final String title;
  final int postsPerDay;
  final List<String> postingTimes;
  final List<String> bestFor;
  final String? description;
  final int sortOrder;
  final bool isActive;

  const PlanPostingSchedule({
    required this.id,
    required this.title,
    required this.postsPerDay,
    this.postingTimes = const [],
    this.bestFor = const [],
    this.description,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory PlanPostingSchedule.fromJson(Map<String, dynamic> json) {
    return PlanPostingSchedule(
      id: json['id'] as String,
      title: json['title'] as String,
      postsPerDay: json['posts_per_day'] as int,
      postingTimes: (json['posting_times'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      bestFor: (json['best_for'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      description: json['description'] as String?,
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

/// Industry option for brand categorization
@immutable
class Industry {
  final String id;
  final String emoji;
  final String name;
  final String? description;
  final int sortOrder;
  final bool isActive;

  const Industry({
    required this.id,
    required this.emoji,
    required this.name,
    this.description,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory Industry.fromJson(Map<String, dynamic> json) {
    return Industry(
      id: json['id'] as String,
      emoji: json['emoji'] as String? ?? '📦',
      name: json['name'] as String,
      description: json['description'] as String?,
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

/// Brand tone option for communication style
@immutable
class BrandTone {
  final String id;
  final String emoji;
  final String name;
  final String? description;
  final int sortOrder;
  final bool isActive;

  const BrandTone({
    required this.id,
    required this.emoji,
    required this.name,
    this.description,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory BrandTone.fromJson(Map<String, dynamic> json) {
    return BrandTone(
      id: json['id'] as String,
      emoji: json['emoji'] as String? ?? '😊',
      name: json['name'] as String,
      description: json['description'] as String?,
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

/// All discovery options bundled together
@immutable
class PlanDiscoveryOptions {
  // 2-step persona selection: top-level categories with sub-personas
  final List<PlanPersona> topLevelPersonas; // Personal, Business (with subPersonas populated)
  final List<PlanPersona> personas;          // All selectable personas flat list (for backward compatibility)
  final List<PlanSuccessGoal> successGoals;
  final List<PlanComfortLevel> comfortLevels;
  final List<PlanVisualStyle> visualStyles;
  final List<PlanPostingSchedule> postingSchedules;
  final List<Industry> industries;
  final List<BrandTone> brandTones;

  const PlanDiscoveryOptions({
    this.topLevelPersonas = const [],
    this.personas = const [],
    this.successGoals = const [],
    this.comfortLevels = const [],
    this.visualStyles = const [],
    this.postingSchedules = const [],
    this.industries = const [],
    this.brandTones = const [],
  });

  factory PlanDiscoveryOptions.fromJson(Map<String, dynamic> json) {
    return PlanDiscoveryOptions(
      topLevelPersonas: (json['top_level_personas'] as List<dynamic>?)
              ?.map((e) => PlanPersona.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      personas: (json['personas'] as List<dynamic>?)
              ?.map((e) => PlanPersona.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      successGoals: (json['success_goals'] as List<dynamic>?)
              ?.map((e) => PlanSuccessGoal.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      comfortLevels: (json['comfort_levels'] as List<dynamic>?)
              ?.map((e) => PlanComfortLevel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      visualStyles: (json['visual_styles'] as List<dynamic>?)
              ?.map((e) => PlanVisualStyle.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      postingSchedules: (json['posting_schedules'] as List<dynamic>?)
              ?.map((e) => PlanPostingSchedule.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      industries: (json['industries'] as List<dynamic>?)
              ?.map((e) => Industry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      brandTones: (json['brand_tones'] as List<dynamic>?)
              ?.map((e) => BrandTone.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
  
  /// Get all sub-personas for a given top-level persona
  List<PlanPersona> getSubPersonasFor(String topLevelId) {
    final topLevel = topLevelPersonas.where((p) => p.id == topLevelId).firstOrNull;
    return topLevel?.subPersonas ?? [];
  }
}

/// AI Generated Strategy from backend
@immutable
class AIGeneratedStrategy {
  final String contentFocus;
  final Map<String, int> contentMix;
  final String visualStyle;
  final String postingSchedule;
  final List<String> postingTimes;
  final String toneOfVoice;
  final List<String> sampleTopics;
  final String imageStyle;
  final List<String> recommendations;

  const AIGeneratedStrategy({
    required this.contentFocus,
    this.contentMix = const {},
    required this.visualStyle,
    required this.postingSchedule,
    this.postingTimes = const [],
    required this.toneOfVoice,
    this.sampleTopics = const [],
    required this.imageStyle,
    this.recommendations = const [],
  });

  factory AIGeneratedStrategy.fromJson(Map<String, dynamic> json) {
    return AIGeneratedStrategy(
      contentFocus: json['content_focus'] as String? ?? '',
      contentMix: (json['content_mix'] as Map<String, dynamic>?)
              ?.map((k, v) => MapEntry(k, v as int)) ??
          {},
      visualStyle: json['visual_style'] as String? ?? '',
      postingSchedule: json['posting_schedule'] as String? ?? '',
      postingTimes: (json['posting_times'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      toneOfVoice: json['tone_of_voice'] as String? ?? '',
      sampleTopics: (json['sample_topics'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      imageStyle: json['image_style'] as String? ?? '',
      recommendations: (json['recommendations'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }
}

/// User's discovery input (basic)
@immutable
class PlanDiscoveryInput {
  final String personaId;
  final String userIntro;
  final String successGoalId;
  final String comfortLevelId;
  final String visualStyleId;

  const PlanDiscoveryInput({
    required this.personaId,
    required this.userIntro,
    required this.successGoalId,
    required this.comfortLevelId,
    required this.visualStyleId,
  });

  Map<String, dynamic> toJson() {
    return {
      'persona_id': personaId,
      'user_intro': userIntro,
      'success_goal_id': successGoalId,
      'comfort_level_id': comfortLevelId,
      'visual_style_id': visualStyleId,
    };
  }
}

/// User's discovery input with FULL context for AI
/// Includes brand assets, products, host images for better AI generation
@immutable
class PlanDiscoveryInputFull extends PlanDiscoveryInput {
  // Asset context
  final bool hasProducts;
  final int productCount;
  final List<String> selectedProductIds;
  final bool hasHostImages;
  final int hostImageCount;
  final bool hasLogo;
  
  // Brand profile context for AI
  final String? industryId;
  final String? toneId;
  final bool useLogoAsWatermark;
  
  // Product details for AI context
  final List<ProductInfo> products;

  const PlanDiscoveryInputFull({
    required super.personaId,
    required super.userIntro,
    required super.successGoalId,
    required super.comfortLevelId,
    required super.visualStyleId,
    required this.hasProducts,
    required this.productCount,
    required this.selectedProductIds,
    required this.hasHostImages,
    required this.hostImageCount,
    required this.hasLogo,
    required this.products,
    this.industryId,
    this.toneId,
    this.useLogoAsWatermark = true,
  });

  @override
  Map<String, dynamic> toJson() {
    return {
      ...super.toJson(),
      'has_products': hasProducts,
      'product_count': productCount,
      'selected_product_ids': selectedProductIds,
      'has_host_images': hasHostImages,
      'host_image_count': hostImageCount,
      'has_logo': hasLogo,
      'products': products.map((p) => p.toJson()).toList(),
      'industry_id': industryId,
      'tone_id': toneId,
      'use_logo_as_watermark': useLogoAsWatermark,
    };
  }
}

/// Product info for AI context
@immutable
class ProductInfo {
  final String id;
  final String name;
  final String? description;
  final String? imageUrl;
  final double? price;
  final String? category;

  const ProductInfo({
    required this.id,
    required this.name,
    this.description,
    this.imageUrl,
    this.price,
    this.category,
  });

  factory ProductInfo.fromJson(Map<String, dynamic> json) {
    return ProductInfo(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      imageUrl: json['image_url'] as String?,
      price: (json['price'] as num?)?.toDouble(),
      category: json['category'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'price': price,
      'category': category,
    };
  }
}
