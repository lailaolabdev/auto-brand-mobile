import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/plan_discovery_model.dart';

class PlanDiscoveryRepository {
  final Dio _dio = DioClient().dio;

  /// Fetch all discovery options from the API
  Future<PlanDiscoveryOptions> getDiscoveryOptions() async {
    try {
      final response = await _dio.get('/content-plans/discovery/options');
      return PlanDiscoveryOptions.fromJson(response.data);
    } catch (e) {
      throw Exception('Failed to fetch discovery options: $e');
    }
  }

  /// Generate AI strategy based on user inputs (basic)
  Future<StrategyGenerationResult> generateStrategy(PlanDiscoveryInput input) async {
    try {
      final response = await _dio.post(
        '/content-plans/discovery/generate-strategy',
        data: input.toJson(),
      );
      return StrategyGenerationResult.fromJson(response.data);
    } catch (e) {
      throw Exception('Failed to generate strategy: $e');
    }
  }

  /// Generate AI strategy with FULL context (products, host images, etc.)
  Future<StrategyGenerationResult> generateStrategyFull(PlanDiscoveryInputFull input) async {
    try {
      final response = await _dio.post(
        '/content-plans/discovery/generate-strategy',
        data: input.toJson(),
      );
      return StrategyGenerationResult.fromJson(response.data);
    } catch (e) {
      throw Exception('Failed to generate strategy: $e');
    }
  }
}

/// Result of strategy generation including all context
class StrategyGenerationResult {
  final AIGeneratedStrategy strategy;
  final PlanPersona persona;
  final PlanSuccessGoal successGoal;
  final PlanComfortLevel comfortLevel;
  final PlanVisualStyle visualStyle;
  final PlanPostingSchedule postingSchedule;

  StrategyGenerationResult({
    required this.strategy,
    required this.persona,
    required this.successGoal,
    required this.comfortLevel,
    required this.visualStyle,
    required this.postingSchedule,
  });

  factory StrategyGenerationResult.fromJson(Map<String, dynamic> json) {
    return StrategyGenerationResult(
      strategy: AIGeneratedStrategy.fromJson(json['strategy'] as Map<String, dynamic>),
      persona: PlanPersona.fromJson(json['persona'] as Map<String, dynamic>),
      successGoal: PlanSuccessGoal.fromJson(json['success_goal'] as Map<String, dynamic>),
      comfortLevel: PlanComfortLevel.fromJson(json['comfort_level'] as Map<String, dynamic>),
      visualStyle: PlanVisualStyle.fromJson(json['visual_style'] as Map<String, dynamic>),
      postingSchedule: PlanPostingSchedule.fromJson(json['posting_schedule'] as Map<String, dynamic>),
    );
  }
}
