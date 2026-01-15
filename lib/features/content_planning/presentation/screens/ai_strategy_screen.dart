import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/plan_discovery_model.dart';
import '../../data/repositories/plan_discovery_repository.dart';
import '../../data/repositories/pricing_repository.dart';
import '../../data/models/pricing_model.dart';

/// AI-Generated Strategy Screen
/// Shows the personalized content strategy and allows user to proceed to payment
class AIStrategyScreen extends StatefulWidget {
  final PlanDiscoveryInput input;
  final PlanDiscoveryOptions? options;

  const AIStrategyScreen({
    super.key,
    required this.input,
    this.options,
  });

  @override
  State<AIStrategyScreen> createState() => _AIStrategyScreenState();
}

class _AIStrategyScreenState extends State<AIStrategyScreen>
    with SingleTickerProviderStateMixin {
  final PlanDiscoveryRepository _discoveryRepository = PlanDiscoveryRepository();
  final PricingRepository _pricingRepository = PricingRepository();

  StrategyGenerationResult? _result;
  ContentPlanPricingResponse? _pricing;
  bool _isLoading = true;
  String? _error;

  // Selected duration for pricing
  String _selectedDuration = '7_days';
  String _selectedFrequency = 'light';

  late AnimationController _animationController;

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
      // Load both strategy and pricing in parallel
      final results = await Future.wait([
        _discoveryRepository.generateStrategy(widget.input),
        _pricingRepository.getContentPlanPricing(currency: 'LAK'),
      ]);

      if (mounted) {
        setState(() {
          _result = results[0] as StrategyGenerationResult;
          _pricing = results[1] as ContentPlanPricingResponse;
          _isLoading = false;

          // Set recommended frequency based on goal
          if (_result!.postingSchedule.id == 'moderate') {
            _selectedFrequency = 'medium';
          } else if (_result!.postingSchedule.id == 'active') {
            _selectedFrequency = 'heavy';
          }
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

  PricingEntry? get _currentPricing {
    return _pricing?.getPrice(_selectedDuration, _selectedFrequency);
  }

  void _proceedToPayment() {
    if (_result == null || _currentPricing == null) return;

    context.push('/content-planning/premium-payment', extra: {
      'selectedProductIds': <String>[],
      'goals': [widget.input.successGoalId],
      'themes': _result!.persona.contentFocus,
      'duration': _selectedDuration,
      'frequency': _selectedFrequency,
      'description': widget.input.userIntro,
      'postingTimes': _result!.strategy.postingTimes,
      'totalPosts': _currentPricing!.totalPosts,
      'totalPrice': _currentPricing!.price,
      'isFree': _currentPricing!.isFree,
      'discoveryInput': widget.input.toJson(),
      'aiStrategy': _result!.strategy,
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

                // Content mix
                _buildContentMix(),
                const SizedBox(height: 24),

                // Sample topics
                _buildSampleTopics(),
                const SizedBox(height: 24),

                // Recommendations
                _buildRecommendations(),
                const SizedBox(height: 24),

                // Duration selection
                _buildDurationSelection(),
                const SizedBox(height: 100), // Space for bottom button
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
                Icons.schedule,
                _result?.strategy.postingSchedule ?? '',
                'Posting',
              ),
              const SizedBox(width: 16),
              _buildStatItem(
                Icons.access_time,
                _result?.strategy.postingTimes.isNotEmpty == true
                    ? _formatTime(_result!.strategy.postingTimes.first)
                    : '7:00 PM',
                'Best Time',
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
            maxLines: 1,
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

  Widget _buildDurationSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '📅 Choose Your Plan Duration',
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: (_pricing?.durations ?? []).map((duration) {
            final pricing = _pricing?.getPrice(duration.id, _selectedFrequency);
            final isSelected = _selectedDuration == duration.id;
            final isFree = pricing?.isFree ?? false;

            return GestureDetector(
              onTap: () => setState(() => _selectedDuration = duration.id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.1)
                      : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : isFree
                            ? AppColors.success
                            : Colors.grey.shade200,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    if (isFree)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'FREE',
                          style: AppTextStyles.small.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    Text(
                      duration.label,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isSelected ? AppColors.primary : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${pricing?.totalPosts ?? duration.days} posts',
                      style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),

        // Price summary
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (_currentPricing?.isFree ?? false)
                ? AppColors.success.withValues(alpha: 0.1)
                : AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_currentPricing?.totalPosts ?? 0} AI-Generated Posts',
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Ready in minutes',
                    style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
              Text(
                _currentPricing?.isFree == true ? 'FREE' : _currentPricing?.priceFormatted ?? '',
                style: AppTextStyles.h2.copyWith(
                  color: (_currentPricing?.isFree ?? false)
                      ? AppColors.success
                      : AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // CTA Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _proceedToPayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: (_currentPricing?.isFree ?? false)
                  ? AppColors.success
                  : AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  (_currentPricing?.isFree ?? false)
                      ? Icons.rocket_launch
                      : Icons.auto_awesome,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Text(
                  (_currentPricing?.isFree ?? false)
                      ? 'Start Free Trial'
                      : 'Create My Content Plan',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatContentType(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  String _formatTime(String time) {
    final hour = int.parse(time.split(':')[0]);
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$displayHour:00 $period';
  }
}
