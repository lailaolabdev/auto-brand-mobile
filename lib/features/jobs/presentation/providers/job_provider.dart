import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/global_websocket_service.dart';
import '../../data/models/job_model.dart';
import '../../data/repositories/job_repository.dart';

/// State for tracking active jobs
class JobState {
  final Map<String, Job> activeJobs;
  final bool isLoading;
  final String? error;

  const JobState({
    this.activeJobs = const {},
    this.isLoading = false,
    this.error,
  });

  JobState copyWith({
    Map<String, Job>? activeJobs,
    bool? isLoading,
    String? error,
  }) {
    return JobState(
      activeJobs: activeJobs ?? this.activeJobs,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }

  /// Get job by ID
  Job? getJob(String jobId) => activeJobs[jobId];

  /// Get jobs for a specific reference
  List<Job> getJobsForReference(String refType, String refId) {
    return activeJobs.values
        .where((job) => job.referenceType == refType && job.referenceId == refId)
        .toList();
  }

  /// Check if there's an active job for a reference
  bool hasActiveJobForReference(String refType, String refId) {
    return activeJobs.values.any((job) =>
        job.referenceType == refType &&
        job.referenceId == refId &&
        (job.status == JobStatus.queued || job.status == JobStatus.processing));
  }

  /// Get active job for a reference (if any)
  Job? getActiveJobForReference(String refType, String refId) {
    try {
      return activeJobs.values.firstWhere((job) =>
          job.referenceType == refType &&
          job.referenceId == refId &&
          (job.status == JobStatus.queued || job.status == JobStatus.processing));
    } catch (e) {
      return null;
    }
  }
}

/// Notifier for managing job state and WebSocket updates
class JobNotifier extends StateNotifier<JobState> {
  final JobRepository _repository;
  final GlobalWebSocketService _wsService;
  StreamSubscription? _wsSubscription;
  final _jobCompletionCallbacks = <String, List<void Function(Job)>>{};

  JobNotifier(this._repository, this._wsService) : super(const JobState()) {
    _initWebSocketListener();
    _loadActiveJobs();
  }

  void _initWebSocketListener() {
    _wsSubscription = _wsService.eventStream.listen((event) {
      _handleWebSocketEvent(event);
    });
    print('JobNotifier: ✅ Subscribed to WebSocket events');
  }

  void _handleWebSocketEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    
    switch (type) {
      case 'job_progress':
        _handleJobProgress(event);
        break;
      case 'job_completed':
        _handleJobCompleted(event);
        break;
      case 'job_failed':
        _handleJobFailed(event);
        break;
    }
  }

  void _handleJobProgress(Map<String, dynamic> event) {
    try {
      final progressEvent = JobProgressEvent.fromJson(event);
      final jobId = progressEvent.jobId;
      
      // Update existing job or create a minimal one
      final existingJob = state.activeJobs[jobId];
      if (existingJob != null) {
        final updatedJob = Job(
          id: jobId,
          userId: existingJob.userId,
          brandId: existingJob.brandId,
          jobType: progressEvent.jobType,
          referenceId: progressEvent.referenceId,
          referenceType: progressEvent.referenceType,
          status: progressEvent.status,
          progress: progressEvent.progress,
          currentStep: progressEvent.currentStep,
          totalSteps: progressEvent.totalSteps,
          currentStepNumber: progressEvent.currentStepNumber,
          createdAt: existingJob.createdAt,
          startedAt: existingJob.startedAt,
          isComplete: false,
          canRetry: false,
        );
        
        state = state.copyWith(
          activeJobs: {...state.activeJobs, jobId: updatedJob},
        );
        print('JobNotifier: 📊 Progress update for job $jobId: ${progressEvent.progress}%');
      }
    } catch (e) {
      print('JobNotifier: ❌ Error handling job progress: $e');
    }
  }

  void _handleJobCompleted(Map<String, dynamic> event) {
    try {
      final completedEvent = JobCompletedEvent.fromJson(event);
      final jobId = completedEvent.jobId;
      
      final existingJob = state.activeJobs[jobId];
      if (existingJob != null) {
        final updatedJob = Job(
          id: jobId,
          userId: existingJob.userId,
          brandId: existingJob.brandId,
          jobType: completedEvent.jobType,
          referenceId: completedEvent.referenceId,
          referenceType: completedEvent.referenceType,
          status: JobStatus.completed,
          progress: 100,
          currentStep: 'Completed!',
          totalSteps: existingJob.totalSteps,
          currentStepNumber: existingJob.totalSteps,
          resultData: completedEvent.resultData,
          createdAt: existingJob.createdAt,
          startedAt: existingJob.startedAt,
          completedAt: completedEvent.timestamp,
          durationMs: completedEvent.durationMs,
          isComplete: true,
          canRetry: false,
        );
        
        state = state.copyWith(
          activeJobs: {...state.activeJobs, jobId: updatedJob},
        );
        print('JobNotifier: ✅ Job $jobId completed');
        
        // Call completion callbacks
        _notifyJobCompletion(updatedJob);
      }
    } catch (e) {
      print('JobNotifier: ❌ Error handling job completed: $e');
    }
  }

  void _handleJobFailed(Map<String, dynamic> event) {
    try {
      final failedEvent = JobFailedEvent.fromJson(event);
      final jobId = failedEvent.jobId;
      
      final existingJob = state.activeJobs[jobId];
      if (existingJob != null) {
        final updatedJob = Job(
          id: jobId,
          userId: existingJob.userId,
          brandId: existingJob.brandId,
          jobType: failedEvent.jobType,
          referenceId: failedEvent.referenceId,
          referenceType: failedEvent.referenceType,
          status: JobStatus.failed,
          progress: existingJob.progress,
          currentStep: 'Failed',
          totalSteps: existingJob.totalSteps,
          currentStepNumber: existingJob.currentStepNumber,
          errorMessage: failedEvent.errorMessage,
          errorCode: failedEvent.errorCode,
          createdAt: existingJob.createdAt,
          startedAt: existingJob.startedAt,
          completedAt: failedEvent.timestamp,
          isComplete: true,
          canRetry: failedEvent.canRetry,
        );
        
        state = state.copyWith(
          activeJobs: {...state.activeJobs, jobId: updatedJob},
        );
        print('JobNotifier: ❌ Job $jobId failed: ${failedEvent.errorMessage}');
        
        // Call completion callbacks (with failed job)
        _notifyJobCompletion(updatedJob);
      }
    } catch (e) {
      print('JobNotifier: ❌ Error handling job failed: $e');
    }
  }

  /// Load active jobs from server
  Future<void> _loadActiveJobs() async {
    state = state.copyWith(isLoading: true);
    try {
      final jobs = await _repository.getActiveJobs();
      final jobMap = {for (var job in jobs) job.id: job};
      state = state.copyWith(activeJobs: jobMap, isLoading: false);
      print('JobNotifier: 📋 Loaded ${jobs.length} active jobs');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      print('JobNotifier: ❌ Failed to load active jobs: $e');
    }
  }

  /// Refresh jobs from server
  Future<void> refresh() async {
    await _loadActiveJobs();
  }

  /// Add a job to tracking
  void trackJob(Job job) {
    state = state.copyWith(
      activeJobs: {...state.activeJobs, job.id: job},
    );
    print('JobNotifier: 👁 Now tracking job ${job.id}');
  }

  /// Remove a job from tracking
  void untrackJob(String jobId) {
    final newJobs = Map<String, Job>.from(state.activeJobs)..remove(jobId);
    state = state.copyWith(activeJobs: newJobs);
  }

  /// Cancel a job
  Future<void> cancelJob(String jobId) async {
    try {
      await _repository.cancelJob(jobId);
      
      final job = state.activeJobs[jobId];
      if (job != null) {
        final cancelledJob = Job(
          id: job.id,
          userId: job.userId,
          brandId: job.brandId,
          jobType: job.jobType,
          referenceId: job.referenceId,
          referenceType: job.referenceType,
          status: JobStatus.cancelled,
          progress: job.progress,
          currentStep: 'Cancelled',
          totalSteps: job.totalSteps,
          currentStepNumber: job.currentStepNumber,
          createdAt: job.createdAt,
          completedAt: DateTime.now(),
          isComplete: true,
          canRetry: false,
        );
        
        state = state.copyWith(
          activeJobs: {...state.activeJobs, jobId: cancelledJob},
        );
      }
      print('JobNotifier: 🚫 Cancelled job $jobId');
    } catch (e) {
      print('JobNotifier: ❌ Failed to cancel job: $e');
      rethrow;
    }
  }

  /// Retry a failed job
  Future<Job> retryJob(String jobId) async {
    try {
      final job = await _repository.retryJob(jobId);
      state = state.copyWith(
        activeJobs: {...state.activeJobs, job.id: job},
      );
      print('JobNotifier: 🔄 Retrying job $jobId');
      return job;
    } catch (e) {
      print('JobNotifier: ❌ Failed to retry job: $e');
      rethrow;
    }
  }

  /// Register a callback for when a job completes
  void onJobComplete(String jobId, void Function(Job) callback) {
    _jobCompletionCallbacks.putIfAbsent(jobId, () => []).add(callback);
  }

  /// Remove a completion callback
  void removeJobCompleteCallback(String jobId, void Function(Job) callback) {
    _jobCompletionCallbacks[jobId]?.remove(callback);
  }

  void _notifyJobCompletion(Job job) {
    final callbacks = _jobCompletionCallbacks[job.id];
    if (callbacks != null) {
      for (final callback in callbacks) {
        callback(job);
      }
      _jobCompletionCallbacks.remove(job.id);
    }
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    super.dispose();
  }
}

/// Provider for job state
final jobNotifierProvider = StateNotifierProvider<JobNotifier, JobState>((ref) {
  final repository = ref.watch(jobRepositoryProvider);
  final wsService = ref.watch(globalWebSocketServiceProvider);
  return JobNotifier(repository, wsService);
});

/// Provider to get a specific job by ID
final jobProvider = Provider.family<Job?, String>((ref, jobId) {
  final state = ref.watch(jobNotifierProvider);
  return state.getJob(jobId);
});

/// Provider to check if there's an active job for a reference
final hasActiveJobProvider = Provider.family<bool, ({String refType, String refId})>((ref, params) {
  final state = ref.watch(jobNotifierProvider);
  return state.hasActiveJobForReference(params.refType, params.refId);
});

/// Provider to get active job for a reference
final activeJobForReferenceProvider = Provider.family<Job?, ({String refType, String refId})>((ref, params) {
  final state = ref.watch(jobNotifierProvider);
  return state.getActiveJobForReference(params.refType, params.refId);
});
