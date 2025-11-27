import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
  String _currentStatus = 'Analyzing your brand...';

  @override
  void initState() {
    super.initState();
    _generateContent();
  }

  Future<void> _generateContent() async {
    try {
      // Simulate progress stages
      await _updateProgress(0.2, 'Analyzing your brand...');
      await Future.delayed(const Duration(seconds: 1));

      await _updateProgress(0.4, 'Creating content themes...');
      await Future.delayed(const Duration(seconds: 1));

      await _updateProgress(0.6, 'Writing captions...');
      await Future.delayed(const Duration(seconds: 1));

      await _updateProgress(0.8, 'Selecting images...');
      await Future.delayed(const Duration(seconds: 1));

      await _updateProgress(0.9, 'Scheduling posts...');

      // Call API
      final storage = SecureStorage();
      final brandId = await storage.getCurrentBrandId();

      if (brandId == null) {
        throw Exception('Brand ID not found');
      }

      final contentPlan = ContentPlan(
        goals: widget.goals,
        themes: widget.themes,
        targetAudience: widget.audience,
        postingTimes: widget.times,
        duration: widget.package.id,
        postsCount: widget.package.postsCount,
      );

      final dio = DioClient().dio;
      final response = await dio.post(
        '/brands/$brandId/content-plan',
        data: contentPlan.toJson(),
      );

      // Log response for debugging
      print('Content Plan Response: ${response.data}');

      await _updateProgress(1.0, 'Complete!');
      await Future.delayed(const Duration(milliseconds: 500));

      if (mounted) {
        // Navigate to success screen
        context.go(
          '/content-planning/success',
          extra: {
            'postsGenerated': widget.package.postsCount,
            'packageName': widget.package.name,
          },
        );
      }
    } catch (e) {
      // Log technical details
      print('ERROR - Content Generation Failed: $e');

      if (mounted) {
        await AppDialog.showError(
          context: context,
          title: 'Generation Failed',
          message:
              'We couldn\'t generate your content plan. Please try again or contact support.',
        );

        // Navigate back to home
        context.go('/home');
      }
    }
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

                Text(
                  'This may take a minute. Please don\'t close the app.',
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
