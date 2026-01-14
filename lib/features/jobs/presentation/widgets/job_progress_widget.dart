import 'package:flutter/material.dart';
import '../../data/models/job_model.dart';

/// A widget that displays job progress with a progress bar and steps
class JobProgressWidget extends StatelessWidget {
  final Job job;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;
  final bool showDetails;

  const JobProgressWidget({
    super.key,
    required this.job,
    this.onCancel,
    this.onRetry,
    this.showDetails = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _getBackgroundColor(theme),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _getBorderColor(theme),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header with status icon and title
          Row(
            children: [
              _buildStatusIcon(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getTitle(),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (job.currentStep != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        job.currentStep!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Action buttons
              if (job.status == JobStatus.processing || 
                  job.status == JobStatus.queued) ...[
                if (onCancel != null)
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: onCancel,
                    tooltip: 'Cancel',
                    style: IconButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                  ),
              ] else if (job.status == JobStatus.failed && job.canRetry) ...[
                if (onRetry != null)
                  TextButton.icon(
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry'),
                    onPressed: onRetry,
                  ),
              ],
            ],
          ),
          
          // Progress bar
          if (job.status == JobStatus.processing || 
              job.status == JobStatus.queued) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: job.progress / 100,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _getProgressColor(theme),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${job.progress}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _getProgressColor(theme),
                  ),
                ),
                if (job.totalSteps > 1)
                  Text(
                    'Step ${job.currentStepNumber} of ${job.totalSteps}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
          
          // Error message
          if (job.status == JobStatus.failed && job.errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer.withOpacity(0.3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 20,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      job.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          
          // Success message with duration
          if (job.status == JobStatus.completed) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 20,
                    color: Colors.green,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      job.durationMs != null
                          ? 'Completed in ${_formatDuration(job.durationMs!)}'
                          : 'Completed successfully!',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.green[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          
          // Details section
          if (showDetails) ...[
            const SizedBox(height: 12),
            Text(
              _getSubtitle(),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusIcon() {
    switch (job.status) {
      case JobStatus.queued:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.hourglass_empty,
            color: Colors.orange,
            size: 24,
          ),
        );
      case JobStatus.processing:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
            ),
          ),
        );
      case JobStatus.completed:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check_circle,
            color: Colors.green,
            size: 24,
          ),
        );
      case JobStatus.failed:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.error,
            color: Colors.red,
            size: 24,
          ),
        );
      case JobStatus.cancelled:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.cancel,
            color: Colors.grey,
            size: 24,
          ),
        );
    }
  }

  Color _getBackgroundColor(ThemeData theme) {
    switch (job.status) {
      case JobStatus.processing:
      case JobStatus.queued:
        return theme.colorScheme.primaryContainer.withOpacity(0.1);
      case JobStatus.completed:
        return Colors.green.withOpacity(0.05);
      case JobStatus.failed:
        return theme.colorScheme.errorContainer.withOpacity(0.1);
      case JobStatus.cancelled:
        return theme.colorScheme.surfaceContainerHighest.withOpacity(0.5);
    }
  }

  Color _getBorderColor(ThemeData theme) {
    switch (job.status) {
      case JobStatus.processing:
      case JobStatus.queued:
        return theme.colorScheme.primary.withOpacity(0.3);
      case JobStatus.completed:
        return Colors.green.withOpacity(0.3);
      case JobStatus.failed:
        return theme.colorScheme.error.withOpacity(0.3);
      case JobStatus.cancelled:
        return theme.colorScheme.outline.withOpacity(0.3);
    }
  }

  Color _getProgressColor(ThemeData theme) {
    if (job.progress >= 75) return Colors.green;
    if (job.progress >= 50) return Colors.blue;
    if (job.progress >= 25) return Colors.orange;
    return theme.colorScheme.primary;
  }

  String _getTitle() {
    switch (job.jobType) {
      case JobType.postGeneration:
        return 'Generating Post';
      case JobType.postRegeneration:
        return 'Updating Post';
      case JobType.contentPlanGeneration:
        return 'Creating Content Plan';
      case JobType.imageGeneration:
        return 'Generating Image';
      case JobType.bulkImport:
        return 'Importing Data';
    }
  }

  String _getSubtitle() {
    final createdAgo = _formatTimeAgo(job.createdAt);
    switch (job.status) {
      case JobStatus.queued:
        return 'Waiting in queue • Started $createdAgo';
      case JobStatus.processing:
        return 'Processing • Started $createdAgo';
      case JobStatus.completed:
        return 'Completed • $createdAgo';
      case JobStatus.failed:
        return 'Failed • $createdAgo';
      case JobStatus.cancelled:
        return 'Cancelled • $createdAgo';
    }
  }

  String _formatDuration(int ms) {
    if (ms < 1000) return '${ms}ms';
    final seconds = ms / 1000;
    if (seconds < 60) return '${seconds.toStringAsFixed(1)}s';
    final minutes = seconds / 60;
    return '${minutes.toStringAsFixed(1)}m';
  }

  String _formatTimeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

/// A compact version of job progress for inline display
class JobProgressIndicator extends StatelessWidget {
  final Job job;
  
  const JobProgressIndicator({
    super.key,
    required this.job,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (job.status == JobStatus.processing) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              value: job.progress / 100,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${job.progress}%',
            style: theme.textTheme.bodySmall,
          ),
        ] else if (job.status == JobStatus.queued) ...[
          const Icon(Icons.hourglass_empty, size: 16, color: Colors.orange),
          const SizedBox(width: 4),
          Text(
            'Queued',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.orange),
          ),
        ] else if (job.status == JobStatus.completed) ...[
          const Icon(Icons.check_circle, size: 16, color: Colors.green),
          const SizedBox(width: 4),
          Text(
            'Done',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.green),
          ),
        ] else if (job.status == JobStatus.failed) ...[
          const Icon(Icons.error, size: 16, color: Colors.red),
          const SizedBox(width: 4),
          Text(
            'Failed',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.red),
          ),
        ],
      ],
    );
  }
}
