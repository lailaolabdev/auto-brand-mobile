import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../models/job_model.dart';

/// Repository for job-related API calls
class JobRepository {
  final DioClient _client;

  JobRepository(this._client);

  /// Get a specific job by ID
  Future<Job> getJob(String jobId) async {
    try {
      final response = await _client.get('/jobs/$jobId');
      return Job.fromJson(response.data);
    } catch (e) {
      rethrow;
    }
  }

  /// Get all jobs for the current user
  Future<List<Job>> getJobs({
    String? status,
    String? type,
    int limit = 20,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (status != null) params['status'] = status;
      if (type != null) params['type'] = type;
      params['limit'] = limit;

      final response = await _client.get('/jobs', queryParameters: params);
      final jobs = (response.data['jobs'] as List)
          .map((json) => Job.fromJson(json))
          .toList();
      return jobs;
    } catch (e) {
      rethrow;
    }
  }

  /// Get active (queued/processing) jobs
  Future<List<Job>> getActiveJobs() async {
    try {
      final response = await _client.get('/jobs/active');
      final jobs = (response.data['jobs'] as List)
          .map((json) => Job.fromJson(json))
          .toList();
      return jobs;
    } catch (e) {
      rethrow;
    }
  }

  /// Get jobs for a specific reference (e.g., post)
  Future<List<Job>> getJobsForReference(String refType, String refId) async {
    try {
      final response = await _client.get('/jobs/reference/$refType/$refId');
      final jobs = (response.data['jobs'] as List)
          .map((json) => Job.fromJson(json))
          .toList();
      return jobs;
    } catch (e) {
      rethrow;
    }
  }

  /// Cancel a job
  Future<void> cancelJob(String jobId) async {
    try {
      await _client.post('/jobs/$jobId/cancel');
    } catch (e) {
      rethrow;
    }
  }

  /// Retry a failed job
  Future<Job> retryJob(String jobId) async {
    try {
      final response = await _client.post('/jobs/$jobId/retry');
      return Job.fromJson(response.data);
    } catch (e) {
      rethrow;
    }
  }

  /// Start async chat for post regeneration
  /// Returns immediately with job info
  Future<AsyncChatResponse> sendAsyncChatMessage({
    required String postId,
    required String message,
    String? quickAction,
  }) async {
    try {
      final response = await _client.post(
        '/posts/$postId/chat/async',
        data: {
          'message': message,
          if (quickAction != null) 'quick_action': quickAction,
        },
      );
      return AsyncChatResponse.fromJson(response.data);
    } on DioException catch (e) {
      // Handle conflict (job already running)
      if (e.response?.statusCode == 409) {
        final existingJob = Job.fromJson(e.response!.data['job']);
        throw JobAlreadyRunningException(existingJob);
      }
      rethrow;
    }
  }
}

/// Exception thrown when a job is already running for the resource
class JobAlreadyRunningException implements Exception {
  final Job existingJob;
  
  JobAlreadyRunningException(this.existingJob);
  
  @override
  String toString() => 'A job is already running: ${existingJob.id}';
}

/// Provider for JobRepository
final jobRepositoryProvider = Provider<JobRepository>((ref) {
  final client = ref.watch(dioClientProvider);
  return JobRepository(client);
});
