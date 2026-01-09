import 'package:flutter/foundation.dart';

/// Duration option from API
@immutable
class DurationOption {
  final String id;
  final String label;
  final int days;
  final bool isFree;
  final int sortOrder;

  const DurationOption({
    required this.id,
    required this.label,
    required this.days,
    this.isFree = false,
    this.sortOrder = 0,
  });

  factory DurationOption.fromJson(Map<String, dynamic> json) {
    return DurationOption(
      id: json['id'] as String,
      label: json['label'] as String,
      days: json['days'] as int,
      isFree: json['is_free'] as bool? ?? false,
      sortOrder: json['sort_order'] as int? ?? 0,
    );
  }
}

/// Frequency option from API
@immutable
class FrequencyOption {
  final String id;
  final String name;
  final int postsPerDay;
  final List<String> postingTimes;
  final bool isPopular;

  const FrequencyOption({
    required this.id,
    required this.name,
    required this.postsPerDay,
    required this.postingTimes,
    this.isPopular = false,
  });

  factory FrequencyOption.fromJson(Map<String, dynamic> json) {
    return FrequencyOption(
      id: json['id'] as String,
      name: json['name'] as String,
      postsPerDay: json['posts_per_day'] as int,
      postingTimes: (json['posting_times'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isPopular: json['is_popular'] as bool? ?? false,
    );
  }

  /// Format posting times for display (e.g., "9:00 AM • 7:00 PM")
  String get formattedPostingTimes {
    return postingTimes.map((t) {
      final hour = int.parse(t.split(':')[0]);
      final period = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$displayHour:00 $period';
    }).join(' • ');
  }
}

/// Pricing matrix entry from API
@immutable
class PricingEntry {
  final String durationId;
  final String frequencyId;
  final double price;
  final String priceFormatted;
  final int totalPosts;
  final bool isFree;
  final bool isPopular;

  const PricingEntry({
    required this.durationId,
    required this.frequencyId,
    required this.price,
    required this.priceFormatted,
    required this.totalPosts,
    this.isFree = false,
    this.isPopular = false,
  });

  factory PricingEntry.fromJson(Map<String, dynamic> json) {
    return PricingEntry(
      durationId: json['duration_id'] as String,
      frequencyId: json['frequency_id'] as String,
      price: (json['price'] as num).toDouble(),
      priceFormatted: json['price_formatted'] as String,
      totalPosts: json['total_posts'] as int,
      isFree: json['is_free'] as bool? ?? false,
      isPopular: json['is_popular'] as bool? ?? false,
    );
  }
}

/// Complete pricing response from API
@immutable
class ContentPlanPricingResponse {
  final String currency;
  final String currencySymbol;
  final List<DurationOption> durations;
  final List<FrequencyOption> frequencies;
  final List<PricingEntry> pricing;

  const ContentPlanPricingResponse({
    required this.currency,
    required this.currencySymbol,
    required this.durations,
    required this.frequencies,
    required this.pricing,
  });

  factory ContentPlanPricingResponse.fromJson(Map<String, dynamic> json) {
    return ContentPlanPricingResponse(
      currency: json['currency'] as String? ?? 'LAK',
      currencySymbol: json['currency_symbol'] as String? ?? '₭',
      durations: (json['durations'] as List<dynamic>?)
              ?.map((e) => DurationOption.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      frequencies: (json['frequencies'] as List<dynamic>?)
              ?.map((e) => FrequencyOption.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      pricing: (json['pricing'] as List<dynamic>?)
              ?.map((e) => PricingEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  /// Get price for a specific duration and frequency
  PricingEntry? getPrice(String durationId, String frequencyId) {
    try {
      return pricing.firstWhere(
        (p) => p.durationId == durationId && p.frequencyId == frequencyId,
      );
    } catch (e) {
      return null;
    }
  }

  /// Get duration by ID
  DurationOption? getDuration(String id) {
    try {
      return durations.firstWhere((d) => d.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Get frequency by ID
  FrequencyOption? getFrequency(String id) {
    try {
      return frequencies.firstWhere((f) => f.id == id);
    } catch (e) {
      return null;
    }
  }
}

