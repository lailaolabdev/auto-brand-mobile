import 'package:freezed_annotation/freezed_annotation.dart';

part 'job_model.freezed.dart';
part 'job_model.g.dart';

/// Job status enum
enum JobStatus {
  queued,
  processing,
  completed,
  failed,
  cancelled,
}

/// Job type enum
enum JobType {
  @JsonValue('post_generation')
  postGeneration,
  @JsonValue('post_regeneration')
  postRegeneration,
  @JsonValue('content_plan_generation')
  contentPlanGeneration,
  @JsonValue('image_generation')
  imageGeneration,
  @JsonValue('bulk_import')
  bulkImport,
}

/// Job model representing an async job
@freezed
class Job with _$Job {
  const factory Job({
    required String id,
    @JsonKey(name: 'user_id') required String userId,
    @JsonKey(name: 'brand_id') String? brandId,
    @JsonKey(name: 'job_type') required JobType jobType,
    @JsonKey(name: 'reference_id') String? referenceId,
    @JsonKey(name: 'reference_type') String? referenceType,
    required JobStatus status,
    @Default(0) int progress,
    @JsonKey(name: 'current_step') String? currentStep,
    @JsonKey(name: 'total_steps') @Default(1) int totalSteps,
    @JsonKey(name: 'current_step_number') @Default(0) int currentStepNumber,
    @JsonKey(name: 'result_data') Map<String, dynamic>? resultData,
    @JsonKey(name: 'error_message') String? errorMessage,
    @JsonKey(name: 'error_code') String? errorCode,
    @JsonKey(name: 'created_at') required DateTime createdAt,
    @JsonKey(name: 'started_at') DateTime? startedAt,
    @JsonKey(name: 'completed_at') DateTime? completedAt,
    @JsonKey(name: 'duration_ms') int? durationMs,
    @JsonKey(name: 'is_complete') @Default(false) bool isComplete,
    @JsonKey(name: 'can_retry') @Default(false) bool canRetry,
  }) = _Job;

  factory Job.fromJson(Map<String, dynamic> json) => _$JobFromJson(json);
}

/// Job progress event from WebSocket
@freezed
class JobProgressEvent with _$JobProgressEvent {
  const factory JobProgressEvent({
    required String type,
    @JsonKey(name: 'job_id') required String jobId,
    @JsonKey(name: 'job_type') required JobType jobType,
    required JobStatus status,
    @Default(0) int progress,
    @JsonKey(name: 'current_step') String? currentStep,
    @JsonKey(name: 'total_steps') @Default(1) int totalSteps,
    @JsonKey(name: 'current_step_number') @Default(0) int currentStepNumber,
    @JsonKey(name: 'reference_id') String? referenceId,
    @JsonKey(name: 'reference_type') String? referenceType,
    required DateTime timestamp,
  }) = _JobProgressEvent;

  factory JobProgressEvent.fromJson(Map<String, dynamic> json) =>
      _$JobProgressEventFromJson(json);
}

/// Job completed event from WebSocket
@freezed
class JobCompletedEvent with _$JobCompletedEvent {
  const factory JobCompletedEvent({
    required String type,
    @JsonKey(name: 'job_id') required String jobId,
    @JsonKey(name: 'job_type') required JobType jobType,
    required JobStatus status,
    @JsonKey(name: 'result_data') Map<String, dynamic>? resultData,
    @JsonKey(name: 'reference_id') String? referenceId,
    @JsonKey(name: 'reference_type') String? referenceType,
    @JsonKey(name: 'duration_ms') @Default(0) int durationMs,
    required DateTime timestamp,
  }) = _JobCompletedEvent;

  factory JobCompletedEvent.fromJson(Map<String, dynamic> json) =>
      _$JobCompletedEventFromJson(json);
}

/// Job failed event from WebSocket
@freezed
class JobFailedEvent with _$JobFailedEvent {
  const factory JobFailedEvent({
    required String type,
    @JsonKey(name: 'job_id') required String jobId,
    @JsonKey(name: 'job_type') required JobType jobType,
    @JsonKey(name: 'error_message') required String errorMessage,
    @JsonKey(name: 'error_code') String? errorCode,
    @JsonKey(name: 'can_retry') @Default(false) bool canRetry,
    @JsonKey(name: 'reference_id') String? referenceId,
    @JsonKey(name: 'reference_type') String? referenceType,
    required DateTime timestamp,
  }) = _JobFailedEvent;

  factory JobFailedEvent.fromJson(Map<String, dynamic> json) =>
      _$JobFailedEventFromJson(json);
}

/// Async chat response when starting a job
@freezed
class AsyncChatResponse with _$AsyncChatResponse {
  const factory AsyncChatResponse({
    required String message,
    required Job job,
    @JsonKey(name: 'user_message') Map<String, dynamic>? userMessage,
    @JsonKey(name: 'changes_planned') Map<String, dynamic>? changesPlanned,
  }) = _AsyncChatResponse;

  factory AsyncChatResponse.fromJson(Map<String, dynamic> json) =>
      _$AsyncChatResponseFromJson(json);
}
