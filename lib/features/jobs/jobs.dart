/// Jobs feature - Async job management with progress tracking
///
/// This feature provides:
/// - Real-time job progress tracking via WebSocket
/// - Job status monitoring (queued, processing, completed, failed)
/// - Progress UI widgets (progress bar, steps, overlays)
/// - Background job execution support

// Models
export 'data/models/job_model.dart';

// Repository
export 'data/repositories/job_repository.dart';

// Providers
export 'presentation/providers/job_provider.dart';

// Widgets
export 'presentation/widgets/job_progress_widget.dart';
export 'presentation/widgets/job_progress_overlay.dart';
