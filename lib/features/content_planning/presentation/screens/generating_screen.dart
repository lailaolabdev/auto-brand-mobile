import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../data/constants/packages_data.dart';
import '../../domain/models/content_plan_model.dart';

class GeneratingScreen extends StatefulWidget {
  final List<String> goals;
  final List<String> themes;
  final String audience;
  final List<String> times;
  final ContentPackage package;

  const GeneratingScreen({
    super.key,
    required this.goals,
    required this.themes,
    required this.audience,
    required this.times,
    required this.package,
  });

  @override
  State<GeneratingScreen> createState() => _GeneratingScreenState();
}

class _GeneratingScreenState extends State<GeneratingScreen> {
  double _progress = 0.0;
  String _currentStatus = 'Starting AI generation...';
  int _postsGenerated = 0;
  int _totalPosts = 0;
  String? _planId;
  Timer? _pollingTimer;
  bool _isPolling = false;

  @override
  void initState() {
    super.initState();
    _totalPosts = widget.package.postsCount;
    _startGeneration();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  /// Start the content generation process
  Future<void> _startGeneration() async {
    try {
      await _updateProgress(0.05, 'Preparing your content plan...');

      // Get brand ID
      final storage = SecureStorage();
      final brandId = await storage.getCurrentBrandId();

      if (brandId == null) {
        throw Exception('Brand ID not found');
      }

      // Prepare request
      final contentPlan = ContentPlan(
        goals: widget.goals,
        themes: widget.themes,
        targetAudience: widget.audience,
        postingTimes: widget.times,
        duration: widget.package.id,
        postsCount: widget.package.postsCount,
      );

      await _updateProgress(0.1, 'Submitting to AI...');

      // POST /content-plan (now returns immediately with 202)
      final dio = DioClient().dio;
      final response = await dio.post(
        '/brands/$brandId/content-plan',
        data: contentPlan.toJson(),
      );

      // Handle async response (202 Accepted)
      print('Content Plan Queued: ${response.data}');

      if (response.statusCode == 202 || response.statusCode == 200) {
        // Extract plan ID
        final responseData = Map<String, dynamic>.from(response.data);
        _planId = responseData['id'] as String?;

        if (_planId == null) {
          throw Exception('Plan ID not received from server');
        }

        // Start polling for status
        await _updateProgress(0.15, 'AI is preparing to generate...');
        _startPolling(brandId, _planId!);
      } else {
        throw Exception('Unexpected response: ${response.statusCode}');
      }
    } catch (e) {
      _handleError(e);
    }
  }

  /// Start polling for generation status
  void _startPolling(String brandId, String planId) {
    if (_isPolling) return;

    _isPolling = true;

    // Poll immediately first time
    _checkStatus(brandId, planId);

    // Then poll every 2 seconds
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _checkStatus(brandId, planId),
    );
  }

  /// Check generation status
  Future<void> _checkStatus(String brandId, String planId) async {
    if (!mounted || !_isPolling) return;

    try {
      final dio = DioClient().dio;
      final response = await dio.get(
        '/brands/$brandId/content-plan/$planId',
        options: Options(
          receiveTimeout:
              const Duration(seconds: 10), // Short timeout for polling
        ),
      );

      final data = Map<String, dynamic>.from(response.data);
      final status = data['status'] as String?;
      final postsGenerated = data['posts_generated'] as int? ?? 0;
      final postsCount = data['posts_count'] as int? ?? _totalPosts;
      final progressPct = data['progress_percentage'] as int? ?? 0;

      print(
          'Status Poll: $status, Progress: $postsGenerated/$postsCount ($progressPct%)');

      if (!mounted) return;

      setState(() {
        _postsGenerated = postsGenerated;
        _totalPosts = postsCount;
      });

      // Handle different statuses
      switch (status) {
        case 'queued':
          await _updateProgress(
            0.2,
            'Your plan is queued...\nWaiting for AI to start',
          );
          break;

        case 'generating':
          // Calculate progress (20% - 95% range for generation)
          final genProgress = 0.2 + (progressPct / 100 * 0.75);
          final currentTheme = data['current_theme'] as String? ?? '';
          final themeName = _formatThemeName(currentTheme);

          await _updateProgress(
            genProgress,
            'Generating post $postsGenerated/$postsCount ($progressPct%)\n${themeName.isNotEmpty ? "Theme: $themeName" : ""}',
          );
          break;

        case 'completed':
          await _handleSuccess(data);
          break;

        case 'failed':
          final errorMsg = data['error_message'] as String? ??
              'Generation failed unexpectedly';
          throw Exception(errorMsg);

        default:
          print('Unknown status: $status');
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.receiveTimeout) {
        // Timeout during polling is OK, will retry
        print('Polling timeout, will retry...');
      } else {
        _handleError(e);
      }
    } catch (e) {
      _handleError(e);
    }
  }

  /// Handle successful completion
  Future<void> _handleSuccess(Map<String, dynamic> planData) async {
    // Stop polling
    _pollingTimer?.cancel();
    _isPolling = false;

    await _updateProgress(1.0, 'Complete! 🎉');

    // Save plan to storage
    final storage = SecureStorage();
    final fullPlanData = <String, dynamic>{
      ...planData,
      'goals': widget.goals,
      'content_themes': widget.themes,
      'target_audience': widget.audience,
      'posting_times': widget.times,
      'duration': widget.package.id,
    };
    await storage.savePlan(_planId!, fullPlanData);

    // Small delay to show 100%
    await Future.delayed(const Duration(milliseconds: 800));

    if (mounted) {
      context.go(
        '/content-planning/success',
        extra: {
          'postsGenerated': _totalPosts,
          'packageName': widget.package.name,
        },
      );
    }
  }

  /// Handle errors
  void _handleError(dynamic error) {
    print('ERROR - Content Generation: $error');

    // Stop polling
    _pollingTimer?.cancel();
    _isPolling = false;

    if (!mounted) return;

    // Show user-friendly error
    String errorMessage = 'We couldn\'t generate your content plan. ';

    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        errorMessage +=
            'The request timed out. Please check your connection and try again.';
      } else if (error.type == DioExceptionType.connectionError) {
        errorMessage += 'Please check your internet connection and try again.';
      } else {
        errorMessage += 'Please try again or contact support.';
      }
    } else {
      errorMessage += 'Please try again or contact support.';
    }

    AppDialog.showError(
      context: context,
      title: 'Generation Failed',
      message: errorMessage,
    ).then((_) {
      if (mounted) {
        context.go('/home');
      }
    });
  }

  /// Format theme name for display
  String _formatThemeName(String theme) {
    if (theme.isEmpty) return '';
    return theme
        .split('_')
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  Future<void> _updateProgress(double progress, String status) async {
    if (mounted) {
      setState(() {
        _progress = progress;
        _currentStatus = status;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => false, // Prevent back during generation
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated icon
                TweenAnimationBuilder(
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  duration: const Duration(seconds: 2),
                  builder: (context, double value, child) {
                    return Transform.rotate(
                      angle: value * 6.3, // 2 * pi
                      child: Icon(
                        Icons.auto_awesome,
                        size: 100,
                        color: AppColors.primary.withOpacity(0.8),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 48),

                Text(
                  'Creating Your Content',
                  style: AppTextStyles.h1,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                Text(
                  _currentStatus,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _progress,
                    minHeight: 8,
                    backgroundColor: AppColors.divider,
                    valueColor: AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  '${(_progress * 100).toInt()}%',
                  style: AppTextStyles.h3.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 48),

                // Post count
                if (_totalPosts > 0)
                  Text(
                    _postsGenerated > 0
                        ? 'Generated $_postsGenerated of $_totalPosts posts'
                        : 'Creating $_totalPosts posts for your brand',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 16),

                Text(
                  'This may take 1-3 minutes depending on the plan size.\nPlease don\'t close the app.',
                  style: AppTextStyles.small.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
