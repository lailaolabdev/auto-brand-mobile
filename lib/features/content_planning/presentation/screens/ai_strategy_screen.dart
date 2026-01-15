import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/plan_discovery_model.dart';
import '../../data/models/brand_setup_model.dart';
import '../../data/repositories/plan_discovery_repository.dart';

/// AI-Generated Strategy Screen
/// Shows the personalized content strategy and proceeds to posting schedule
class AIStrategyScreen extends StatefulWidget {
  final PlanDiscoveryInput input;
  final PlanDiscoveryOptions? options;
  final BrandSetupStatus? brandStatus;

  const AIStrategyScreen({
    super.key,
    required this.input,
    this.options,
    this.brandStatus,
  });

  @override
  State<AIStrategyScreen> createState() => _AIStrategyScreenState();
}

class _AIStrategyScreenState extends State<AIStrategyScreen>
    with SingleTickerProviderStateMixin {
  final PlanDiscoveryRepository _discoveryRepository = PlanDiscoveryRepository();

  StrategyGenerationResult? _result;
  bool _isLoading = true;
  String? _error;

  late AnimationController _animationController;

  // Get full input if available
  PlanDiscoveryInputFull? get _fullInput {
    if (widget.input is PlanDiscoveryInputFull) {
      return widget.input as PlanDiscoveryInputFull;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _loadStrategy();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadStrategy() async {
    try {
      // Use full strategy generation if we have full input
      final strategy = _fullInput != null
          ? await _discoveryRepository.generateStrategyFull(_fullInput!)
          : await _discoveryRepository.generateStrategy(widget.input);

      if (mounted) {
        setState(() {
          _result = strategy;
          _isLoading = false;
        });
        _animationController.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _proceedToPostingSchedule() {
    if (_result == null) return;

    // Navigate to posting schedule (timing screen) with all context
    context.push('/content-planning/posting-schedule', extra: {
      'selectedProductIds': _fullInput?.selectedProductIds ?? <String>[],
      'goals': [widget.input.successGoalId],
      'themes': _result!.persona.contentFocus,
      'description': widget.input.userIntro,
      'discoveryInput': widget.input.toJson(),
      'aiStrategy': {
        'content_focus': _result!.strategy.contentFocus,
        'content_mix': _result!.strategy.contentMix,
        'visual_style': _result!.strategy.visualStyle,
        'posting_schedule': _result!.strategy.postingSchedule,
        'posting_times': _result!.strategy.postingTimes,
        'tone_of_voice': _result!.strategy.toneOfVoice,
        'image_style': _result!.strategy.imageStyle,
        'recommendations': _result!.strategy.recommendations,
      },
      // Pass asset context
      'hasProducts': _fullInput?.hasProducts ?? widget.brandStatus?.hasProducts ?? false,
      'productCount': _fullInput?.productCount ?? widget.brandStatus?.productCount ?? 0,
      'hasHostImages': _fullInput?.hasHostImages ?? widget.brandStatus?.hasHostImages ?? false,
      'hostImageCount': _fullInput?.hostImageCount ?? widget.brandStatus?.hostImageCount ?? 0,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: _isLoading
          ? _buildLoading()
          : _error != null
              ? _buildError()
              : _buildContent(),
      // Fixed bottom button
      bottomNavigationBar: _isLoading || _error != null
          ? null
          : _buildBottomButton(),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.7)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.auto_awesome, color: Colors.white, size: 40),
          ),
          const SizedBox(height: 24),
          Text(
            'Creating Your Strategy...',
            style: AppTextStyles.h3,
          ),
          const SizedBox(height: 8),
          Text(
            'Our AI is analyzing your inputs',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 32),
          const CircularProgressIndicator(),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64, color: AppColors.error),
          const SizedBox(height: 16),
          Text('Something went wrong', style: AppTextStyles.h3),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              _error ?? '',
              style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () {
              setState(() {
                _isLoading = true;
                _error = null;
              });
              _loadStrategy();
            },
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return CustomScrollView(
      slivers: [
        // App Bar
        SliverAppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          pinned: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            onPressed: () => context.pop(),
          ),
          title: Text(
            'Your AI Strategy',
            style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
          centerTitle: true,
        ),

        // Content
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Strategy header
                _buildStrategyHeader(),
                const SizedBox(height: 24),

                // Assets being used
                _buildAssetsSection(),
                const SizedBox(height: 24),

                // Content mix
                _buildContentMix(),
                const SizedBox(height: 24),

                // Sample topics
                _buildSampleTopics(),
                const SizedBox(height: 24),

                // Recommendations
                _buildRecommendations(),
                const SizedBox(height: 40), // Space for bottom button
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStrategyHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.1),
            AppColors.primary.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.auto_awesome, color: Colors.deepPurple, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Personalized For You',
                      style: AppTextStyles.small.copyWith(color: AppColors.primary),
                    ),
                    Text(
                      _result?.strategy.contentFocus ?? '',
                      style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: AppColors.primary.withValues(alpha: 0.2)),
          const SizedBox(height: 16),

          // Quick stats
          Row(
            children: [
              _buildStatItem(
                Icons.record_voice_over,
                _result?.strategy.toneOfVoice ?? '',
                'Tone',
              ),
              const SizedBox(width: 16),
              _buildStatItem(
                Icons.palette,
                _result?.visualStyle.title ?? '',
                'Style',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  /// Shows what assets the AI will use for content generation
  Widget _buildAssetsSection() {
    final hasProducts = _fullInput?.hasProducts ?? widget.brandStatus?.hasProducts ?? false;
    final productCount = _fullInput?.productCount ?? widget.brandStatus?.productCount ?? 0;
    final hasHostImages = _fullInput?.hasHostImages ?? widget.brandStatus?.hasHostImages ?? false;
    final hostImageCount = _fullInput?.hostImageCount ?? widget.brandStatus?.hostImageCount ?? 0;

    // Only show if there are assets
    if (!hasProducts && !hasHostImages) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '🎨 Assets AI Will Use',
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
          ),
          child: Column(
            children: [
              if (hasProducts)
                _buildAssetRow(
                  icon: Icons.inventory_2,
                  title: '$productCount Products',
                  subtitle: 'Product images & details for content',
                ),
              if (hasProducts && hasHostImages) const SizedBox(height: 12),
              if (hasHostImages)
                _buildAssetRow(
                  icon: Icons.person,
                  title: '$hostImageCount Host Photos',
                  subtitle: widget.input.comfortLevelId == 'behind_scenes'
                      ? 'Used for workspace & team shots'
                      : 'Used for personalized content',
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAssetRow({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.success, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                subtitle,
                style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Icon(Icons.check_circle, color: AppColors.success, size: 20),
      ],
    );
  }

  Widget _buildContentMix() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '📊 Your Content Mix',
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: _result?.strategy.contentMix.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatContentType(entry.key),
                              style: AppTextStyles.body,
                            ),
                            Text(
                              '${entry.value}%',
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: entry.value / 100,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: AlwaysStoppedAnimation(AppColors.primary),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  );
                }).toList() ??
                [],
          ),
        ),
      ],
    );
  }

  Widget _buildSampleTopics() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '💡 Sample Content Ideas',
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        ...(_result?.strategy.sampleTopics ?? []).map((topic) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline, color: Colors.amber.shade600, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(topic, style: AppTextStyles.body),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildRecommendations() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '✨ AI Recommendations',
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.green.shade200),
          ),
          child: Column(
            children: (_result?.strategy.recommendations ?? []).map((rec) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle, color: Colors.green.shade600, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        rec,
                        style: AppTextStyles.body.copyWith(color: Colors.green.shade800),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  /// Fixed bottom button
  Widget _buildBottomButton() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _proceedToPostingSchedule,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Choose Posting Schedule',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, color: Colors.white, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatContentType(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isNotEmpty ? word[0].toUpperCase() + word.substring(1) : '')
        .join(' ');
  }
}
