import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/job_model.dart';
import '../providers/job_provider.dart';
import 'job_progress_widget.dart';

/// A bottom sheet overlay showing job progress
class JobProgressBottomSheet extends ConsumerWidget {
  final String jobId;
  final VoidCallback? onComplete;
  final VoidCallback? onFailed;
  final bool dismissOnComplete;
  final String? title;

  const JobProgressBottomSheet({
    super.key,
    required this.jobId,
    this.onComplete,
    this.onFailed,
    this.dismissOnComplete = false,
    this.title,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(jobProvider(jobId));
    final jobNotifier = ref.read(jobNotifierProvider.notifier);

    // Handle completion
    if (job?.isComplete == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (job!.status == JobStatus.completed) {
          onComplete?.call();
          if (dismissOnComplete) {
            Navigator.of(context).pop(job);
          }
        } else if (job.status == JobStatus.failed) {
          onFailed?.call();
        }
      });
    }

    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Title
          if (title != null) ...[
            Text(
              title!,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
          ],

          // Job progress
          if (job != null)
            JobProgressWidget(
              job: job,
              onCancel: () => _cancelJob(context, jobNotifier, jobId),
              onRetry: () => _retryJob(context, jobNotifier, jobId),
            )
          else
            const Center(
              child: CircularProgressIndicator(),
            ),

          const SizedBox(height: 16),

          // Dismiss button (only when complete or failed)
          if (job?.isComplete == true) ...[
            FilledButton(
              onPressed: () => Navigator.of(context).pop(job),
              child: Text(
                job!.status == JobStatus.completed ? 'View Result' : 'Close',
              ),
            ),
          ] else ...[
            // Info text
            Text(
              'You can leave this screen. We\'ll notify you when done!',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Continue in Background'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _cancelJob(
    BuildContext context,
    JobNotifier notifier,
    String jobId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Job?'),
        content: const Text(
          'Are you sure you want to cancel this generation? Progress will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep Going'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await notifier.cancelJob(jobId);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to cancel: $e')),
          );
        }
      }
    }
  }

  Future<void> _retryJob(
    BuildContext context,
    JobNotifier notifier,
    String jobId,
  ) async {
    try {
      await notifier.retryJob(jobId);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to retry: $e')),
        );
      }
    }
  }
}

/// Show job progress bottom sheet
Future<Job?> showJobProgressSheet(
  BuildContext context, {
  required String jobId,
  String? title,
  bool dismissOnComplete = false,
  VoidCallback? onComplete,
  VoidCallback? onFailed,
}) {
  return showModalBottomSheet<Job>(
    context: context,
    isDismissible: true,
    enableDrag: true,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => JobProgressBottomSheet(
      jobId: jobId,
      title: title,
      dismissOnComplete: dismissOnComplete,
      onComplete: onComplete,
      onFailed: onFailed,
    ),
  );
}

/// A floating widget showing job progress (for inline display)
class JobProgressFloatingWidget extends ConsumerWidget {
  final String jobId;
  final VoidCallback? onTap;
  final VoidCallback? onComplete;

  const JobProgressFloatingWidget({
    super.key,
    required this.jobId,
    this.onTap,
    this.onComplete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(jobProvider(jobId));

    if (job == null) return const SizedBox.shrink();

    // Handle completion callback
    if (job.isComplete && job.status == JobStatus.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        onComplete?.call();
      });
    }

    return GestureDetector(
      onTap: onTap ?? () => showJobProgressSheet(context, jobId: jobId),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (job.status == JobStatus.processing) ...[
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  value: job.progress / 100,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .onPrimaryContainer
                      .withOpacity(0.2),
                  valueColor: AlwaysStoppedAnimation(
                    Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${job.progress}%',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ] else if (job.status == JobStatus.queued) ...[
              Icon(
                Icons.hourglass_empty,
                size: 16,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 4),
              Text(
                'Queued',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontSize: 12,
                ),
              ),
            ] else if (job.status == JobStatus.completed) ...[
              Icon(
                Icons.check_circle,
                size: 16,
                color: Colors.green[700],
              ),
              const SizedBox(width: 4),
              Text(
                'Done!',
                style: TextStyle(
                  color: Colors.green[700],
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ] else if (job.status == JobStatus.failed) ...[
              const Icon(
                Icons.error,
                size: 16,
                color: Colors.red,
              ),
              const SizedBox(width: 4),
              const Text(
                'Failed',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
