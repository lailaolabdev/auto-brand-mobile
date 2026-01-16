import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/brand_setup_model.dart';
import '../../data/repositories/brand_setup_repository.dart';
import '../widgets/setup_prompt_bottom_sheet.dart';

class PlanningIntroScreen extends StatefulWidget {
  const PlanningIntroScreen({super.key});

  @override
  State<PlanningIntroScreen> createState() => _PlanningIntroScreenState();
}

class _PlanningIntroScreenState extends State<PlanningIntroScreen> {
  final BrandSetupRepository _repository = BrandSetupRepository();

  bool _isCheckingSetup = false;
  BrandSetupStatus? _setupStatus;

  @override
  void initState() {
    super.initState();
    // Pre-fetch setup status in background
    _prefetchSetupStatus();
  }

  Future<void> _prefetchSetupStatus() async {
    try {
      final status = await _repository.getSetupStatus();
      if (mounted) {
        setState(() => _setupStatus = status);
      }
    } catch (e) {
      // Ignore prefetch errors, will check again on start
      print('Prefetch setup status failed: $e');
    }
  }

  Future<void> _startPlanning() async {
    setState(() => _isCheckingSetup = true);

    try {
      // IMPORTANT: Don't show asset prompts here!
      // The smart prompts are now shown INSIDE the guided discovery flow
      // based on what the user selects (persona, comfort level, etc.)
      // This ensures we only ask for relevant assets.
      
      // Go directly to guided discovery - it handles smart prompts
      if (mounted) {
        context.push('/content-planning/discover');
      }
    } catch (e) {
      print('Error starting planning: $e');
      // On error, proceed to discovery screen anyway
      if (mounted) {
        context.push('/content-planning/discover');
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingSetup = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 40),
                    // Illustration
                    Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary.withOpacity(0.1),
                            AppColors.primary.withOpacity(0.05),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            size: 70,
                            color: AppColors.primary,
                          ),
                          Positioned(
                            bottom: 30,
                            right: 30,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.calendar_today,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    Text(
                      'Let\'s Plan Your Content',
                      style: AppTextStyles.h1,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'Our AI will create a complete content strategy for your brand. We\'ll ask a few questions to understand your goals.',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 40),

                    // Benefits list
                    _buildBenefit(Icons.calendar_month, 'Complete content calendar'),
                    _buildBenefit(Icons.edit_note, 'AI-written captions'),
                    _buildBenefit(Icons.image_outlined, 'AI-generated images'),
                    _buildBenefit(Icons.schedule, 'Automated scheduling'),
                    _buildBenefit(Icons.inventory_2_outlined, 'Product-focused content'),
                    const SizedBox(height: 40),

                    // Setup status hint
                    if (_setupStatus != null && _setupStatus!.hasProducts)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.success.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${_setupStatus!.productCount} product${_setupStatus!.productCount == 1 ? '' : 's'} ready for content',
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.success,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Fixed bottom buttons
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isCheckingSetup ? null : _startPlanning,
                      child: _isCheckingSetup
                          ? SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : const Text('Start Planning →'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.go('/home'),
                    child: const Text('Maybe Later'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefit(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 24,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(text, style: AppTextStyles.bodyMedium),
          ),
        ],
      ),
    );
  }
}
