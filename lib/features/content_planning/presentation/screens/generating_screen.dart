import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../core/services/global_websocket_service.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../data/constants/packages_data.dart';
import '../../domain/models/content_plan_model.dart';

class GeneratingScreen extends StatefulWidget {
  final List<String> selectedProductIds;
  final List<String> goals;
  final List<String> themes;
  final String audience;
  final List<String> times;
  final ContentPackage package;
  
  // Content Mix Strategy (percentage-based distribution from AI)
  // e.g., {"thought_leadership": 35, "behind_scenes": 25, "industry_insights": 25}
  final Map<String, int>? contentMix;
  
  // Discovery Flow Context (for persona-aware AI prompts)
  final String? personaId;        // personal_brand, product_sales, content_creator, local_business
  final String? userIntro;        // User's self-description
  final String? successGoalId;    // brand_awareness, drive_sales, build_authority, business_growth
  final String? comfortLevelId;   // love_camera, sometimes, behind_scenes
  final String? visualStyleId;    // clean_professional, bold_colorful, etc.

  const GeneratingScreen({
    super.key,
    this.selectedProductIds = const [],
    required this.goals,
    required this.themes,
    required this.audience,
    required this.times,
    required this.package,
    this.contentMix, // Percentage-based distribution from AI strategy
    // Discovery Flow Context
    this.personaId,
    this.userIntro,
    this.successGoalId,
    this.comfortLevelId,
    this.visualStyleId,
  });

  @override
  State<GeneratingScreen> createState() => _GeneratingScreenState();
}

class _GeneratingScreenState extends State<GeneratingScreen>
    with SingleTickerProviderStateMixin {
  double _progress = 0.0;
  String _currentStatus = 'Starting AI generation...';
  int _postsGenerated = 0;
  int _totalPosts = 0;
  String? _planId;
  
  // WebSocket instead of polling
  final GlobalWebSocketService _webSocketService = GlobalWebSocketService();
  StreamSubscription<WebSocketEvent>? _wsSubscription;
  Timer? _fallbackTimer; // Only used if WebSocket fails
  bool _usingWebSocket = false;
  
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _totalPosts = widget.package.postsCount;
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(); // Continuous rotation
    _connectWebSocket();
    _startGeneration();
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    _fallbackTimer?.cancel();
    if (_planId != null) {
      _webSocketService.unsubscribeFromContentPlan(_planId!);
    }
    _animationController.dispose();
    super.dispose();
  }

  /// Connect to WebSocket and listen for events
  Future<void> _connectWebSocket() async {
    try {
      // Connect if not already connected
      if (!_webSocketService.isConnected) {
        await _webSocketService.connect();
      }

      // Listen for WebSocket events
      _wsSubscription = _webSocketService.events.listen(_handleWebSocketEvent);
      _usingWebSocket = true;
      print('📡 [GENERATING] WebSocket connected, listening for events');
    } catch (e) {
      print('📡 [GENERATING] WebSocket connection failed: $e');
      _usingWebSocket = false;
    }
  }

  /// Handle incoming WebSocket events
  void _handleWebSocketEvent(WebSocketEvent event) {
    if (!mounted) return;

    // Only process events for our plan
    if (event.planId != _planId) return;

    print('📡 [GENERATING] Received WS event: ${event.type}');

    switch (event.type) {
      case 'content_plan_progress':
        _handleProgressEvent(event);
        break;
      case 'content_plan_completed':
        _handleCompletedEvent(event);
        break;
      case 'content_plan_failed':
        _handleFailedEvent(event);
        break;
    }
  }

  /// Handle progress update from WebSocket
  void _handleProgressEvent(WebSocketEvent event) {
    final progressPct = event.progressPercentage ?? 0;
    final postsGenerated = event.postsGenerated ?? 0;
    final postsCount = event.postsCount ?? _totalPosts;
    final currentTheme = event.currentTheme ?? '';

    print('📡 [GENERATING] Progress: $progressPct%, Posts: $postsGenerated/$postsCount');

    if (!mounted) return;

    setState(() {
      _postsGenerated = postsGenerated;
      _totalPosts = postsCount;
    });

    // Calculate progress (20% - 95% range for generation)
    final genProgress = 0.2 + (progressPct / 100 * 0.75);
    final themeName = _formatThemeName(currentTheme);

    _updateProgress(
      genProgress,
      'Generating post $postsGenerated/$postsCount\n${themeName.isNotEmpty ? "Theme: $themeName" : ""}',
    );
  }

  /// Handle completion from WebSocket
  Future<void> _handleCompletedEvent(WebSocketEvent event) async {
    print('📡 [GENERATING] Content plan completed!');
    
    // Cancel any fallback timer
    _fallbackTimer?.cancel();

    // Fetch full plan data from API
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/content-plans/$_planId');
      final planData = Map<String, dynamic>.from(response.data);
      await _handleSuccess(planData);
    } catch (e) {
      print('📡 [GENERATING] Error fetching completed plan: $e');
      _handleError(e);
    }
  }

  /// Handle failure from WebSocket
  void _handleFailedEvent(WebSocketEvent event) {
    final errorMsg = event.message ?? 'Generation failed unexpectedly';
    print('📡 [GENERATING] Content plan failed: $errorMsg');
    _handleError(Exception(errorMsg));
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

      // Prepare request (now includes persona context for persona-aware AI prompts)
      // AND content_mix for percentage-based distribution
      final contentPlan = ContentPlan(
        selectedProductIds: widget.selectedProductIds,
        goals: widget.goals,
        themes: widget.themes,
        targetAudience: widget.audience,
        postingTimes: widget.times,
        duration: widget.package.id,
        postsCount: widget.package.postsCount,
        contentMix: widget.contentMix, // Pass percentage-based distribution from AI strategy
        // Discovery Flow Context
        personaId: widget.personaId,
        userIntro: widget.userIntro,
        successGoalId: widget.successGoalId,
        comfortLevelId: widget.comfortLevelId,
        visualStyleId: widget.visualStyleId,
      );
      
      print('🎭 [GENERATING] Persona: ${widget.personaId}, Goal: ${widget.successGoalId}');
      print('📊 [GENERATING] Content mix: ${widget.contentMix}');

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

        await _updateProgress(0.15, 'AI is preparing to generate...');

        // Subscribe to WebSocket events for this plan
        if (_usingWebSocket && _webSocketService.isConnected) {
          _webSocketService.subscribeToContentPlan(_planId!);
          print('📡 [GENERATING] Subscribed to plan: $_planId');
          
          // Start fallback polling with longer interval (in case WS fails)
          _startFallbackPolling(brandId, _planId!);
        } else {
          // Fallback to regular polling if WebSocket not available
          print('📡 [GENERATING] WebSocket not available, using polling');
          _startFallbackPolling(brandId, _planId!, useShortInterval: true);
        }
      } else {
        throw Exception('Unexpected response: ${response.statusCode}');
      }
    } catch (e) {
      _handleError(e);
    }
  }

  /// Start fallback polling (longer interval when WebSocket is active)
  void _startFallbackPolling(String brandId, String planId, {bool useShortInterval = false}) {
    _fallbackTimer?.cancel();
    
    // Check immediately first
    _checkStatus(brandId, planId);

    // Use longer interval (10s) when WebSocket is active, shorter (3s) when it's the primary method
    final interval = useShortInterval 
        ? const Duration(seconds: 3) 
        : const Duration(seconds: 10);
    
    _fallbackTimer = Timer.periodic(interval, (_) {
      _checkStatus(brandId, planId);
    });
    
    print('📡 [GENERATING] Fallback polling started (interval: ${interval.inSeconds}s)');
  }

  /// Check generation status (fallback polling)
  Future<void> _checkStatus(String brandId, String planId) async {
    if (!mounted) return;

    try {
      final dio = DioClient().dio;
      final response = await dio.get(
        '/content-plans/$planId',
        options: Options(
          receiveTimeout:
              const Duration(seconds: 10), // Short timeout for polling
        ),
      );

      final data = Map<String, dynamic>.from(response.data);
      final status = data['status'] as String?;

      // Parse progress data with better type handling
      int postsGenerated = 0;
      int postsCount = _totalPosts;
      int progressPct = 0;

      // Try different field types (int vs double)
      if (data['posts_generated'] != null) {
        if (data['posts_generated'] is int) {
          postsGenerated = data['posts_generated'] as int;
        } else if (data['posts_generated'] is double) {
          postsGenerated = (data['posts_generated'] as double).toInt();
        }
      }

      if (data['posts_count'] != null) {
        if (data['posts_count'] is int) {
          postsCount = data['posts_count'] as int;
        } else if (data['posts_count'] is double) {
          postsCount = (data['posts_count'] as double).toInt();
        }
      }

      if (data['progress_percentage'] != null) {
        if (data['progress_percentage'] is int) {
          progressPct = data['progress_percentage'] as int;
        } else if (data['progress_percentage'] is double) {
          progressPct = (data['progress_percentage'] as double).toInt();
        }
      }

      print(
          '📡 [GENERATING] Fallback poll: $status, Posts: $postsGenerated/$postsCount, Progress: $progressPct%');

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
            'Generating post $postsGenerated/$postsCount\n${themeName.isNotEmpty ? "Theme: $themeName" : ""}',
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
          print('📡 [GENERATING] Unknown status: $status');
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.receiveTimeout) {
        // Timeout during polling is OK, will retry
        print('📡 [GENERATING] Polling timeout, will retry...');
      } else {
        _handleError(e);
      }
    } catch (e) {
      _handleError(e);
    }
  }

  /// Handle successful completion
  Future<void> _handleSuccess(Map<String, dynamic> planData) async {
    // Stop polling and WebSocket subscription
    _fallbackTimer?.cancel();
    _wsSubscription?.cancel();
    if (_planId != null) {
      _webSocketService.unsubscribeFromContentPlan(_planId!);
    }

    await _updateProgress(1.0, 'Complete! 🎉');

    // Save plan to storage with ALL required fields
    final storage = SecureStorage();

    // Ensure all required fields are present
    final fullPlanData = <String, dynamic>{
      // Core fields from API (completed response should have these)
      'id': planData['id'] ?? _planId,
      'brand_id': planData['brand_id'] ?? await storage.getCurrentBrandId(),
      'user_id': planData['user_id'] ?? 'current-user',
      'name': planData['name'] ?? _generatePlanName(),
      'status': planData['status'] ?? 'completed',
      'posts_count': planData['posts_count'] ?? _totalPosts,

      // Dates
      'start_date': planData['start_date'] ?? DateTime.now().toIso8601String(),
      'end_date': planData['end_date'] ?? _calculateEndDate().toIso8601String(),
      'created_at': planData['created_at'] ?? DateTime.now().toIso8601String(),
      'updated_at': planData['updated_at'] ?? DateTime.now().toIso8601String(),

      // Wizard data
      'goals': widget.goals,
      'content_themes': widget.themes,
      'target_audience': widget.audience,
      'posting_times': widget.times,
      'duration': widget.package.id,

      // Optional fields from API
      if (planData['completed_at'] != null)
        'completed_at': planData['completed_at'],
      if (planData['content_mix'] != null)
        'content_mix': planData['content_mix'],
    };

    print('Saving plan with data: ${fullPlanData.keys.join(", ")}');
    await storage.savePlan(_planId!, fullPlanData);
    print('Plan saved successfully: $_planId');

    // Small delay to show 100%
    await Future.delayed(const Duration(milliseconds: 800));

    if (mounted) {
      context.go(
        '/content-planning/success',
        extra: {
          'postsGenerated': _totalPosts,
          'packageName': widget.package.name,
          'planId': _planId, // Pass planId for post review
        },
      );
    }
  }

  /// Generate plan name based on package
  String _generatePlanName() {
    final now = DateTime.now();
    final monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];

    final month = monthNames[now.month - 1];
    final year = now.year;

    switch (widget.package.id) {
      case '7_days':
        return '7-Day Plan • $month $year';
      case '1_month':
        return '$month Campaign';
      case '3_months':
        final quarter = ((now.month - 1) ~/ 3) + 1;
        return 'Q$quarter $year Plan';
      case '6_months':
        final half = now.month <= 6 ? '1' : '2';
        return '$year H$half Strategy';
      default:
        return '$month ${widget.package.name}';
    }
  }

  /// Calculate end date based on package duration
  DateTime _calculateEndDate() {
    final start = DateTime.now();

    switch (widget.package.id) {
      case '7_days':
        return start.add(const Duration(days: 7));
      case '1_month':
        return DateTime(start.year, start.month + 1, start.day);
      case '3_months':
        return DateTime(start.year, start.month + 3, start.day);
      case '6_months':
        return DateTime(start.year, start.month + 6, start.day);
      default:
        return start.add(const Duration(days: 30));
    }
  }

  /// Handle errors
  void _handleError(dynamic error) {
    print('📡 [GENERATING] ERROR: $error');

    // Stop polling and WebSocket subscription
    _fallbackTimer?.cancel();
    _wsSubscription?.cancel();
    if (_planId != null) {
      _webSocketService.unsubscribeFromContentPlan(_planId!);
    }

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
                // Animated icon - continuous rotation
                AnimatedBuilder(
                  animation: _animationController,
                  builder: (context, child) {
                    return Transform.rotate(
                      angle: _animationController.value * 6.28318, // 2 * pi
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
