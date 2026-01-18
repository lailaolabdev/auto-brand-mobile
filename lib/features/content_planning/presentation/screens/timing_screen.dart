import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/constants/packages_data.dart';
import '../../data/models/pricing_model.dart';
import '../../data/repositories/pricing_repository.dart';

class TimingScreen extends StatefulWidget {
  final List<String> selectedProductIds;
  final List<String> goals;
  final List<String> themes;
  final String? description;
  final Map<String, dynamic>? discoveryInput;
  final Map<String, dynamic>? aiStrategy;
  final bool hasProducts;
  final int productCount;
  final bool hasHostImages;
  final int hostImageCount;

  const TimingScreen({
    super.key,
    this.selectedProductIds = const [],
    required this.goals,
    required this.themes,
    this.description,
    this.discoveryInput,
    this.aiStrategy,
    this.hasProducts = false,
    this.productCount = 0,
    this.hasHostImages = false,
    this.hostImageCount = 0,
  });

  @override
  State<TimingScreen> createState() => _TimingScreenState();
}

class _TimingScreenState extends State<TimingScreen> {
  final PricingRepository _pricingRepository = PricingRepository();
  
  ContentPlanPricingResponse? _pricingData;
  bool _isLoading = true;
  
  // Selected options - Default to FREE quick test (1 day + light)
  String _selectedDurationId = '1_day'; // Default to 1 day (quick test - free)
  String _selectedFrequencyId = 'light'; // Default to light (free)

  @override
  void initState() {
    super.initState();
    _loadPricing();
  }

  Future<void> _loadPricing() async {
    setState(() => _isLoading = true);
    try {
      // Fetch pricing in LAK (Lao Kip) - default currency for Laos launch
      _pricingData = await _pricingRepository.getContentPlanPricing(currency: 'LAK');
      
      // Keep default to FREE quick test (1 day + light) - already set in state
      // Only update if 1_day doesn't exist
      if (_pricingData != null && _pricingData!.durations.isNotEmpty) {
        final hasQuickTest = _pricingData!.durations.any((d) => d.id == '1_day');
        if (!hasQuickTest) {
          // Fallback to 3_days if 1_day not available
          final hasFreeTrial = _pricingData!.durations.any((d) => d.id == '3_days');
          _selectedDurationId = hasFreeTrial ? '3_days' : _pricingData!.durations.first.id;
        }
      }
    } catch (e) {
      print('Error loading pricing: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  PricingEntry? get _currentPricing {
    return _pricingData?.getPrice(_selectedDurationId, _selectedFrequencyId);
  }

  DurationOption? get _currentDuration {
    return _pricingData?.getDuration(_selectedDurationId);
  }

  FrequencyOption? get _currentFrequency {
    return _pricingData?.getFrequency(_selectedFrequencyId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Posting Schedule'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: _buildProgressBar(3, 4),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // === SECTION 1: Plan Duration (TOP) ===
                        Text(
                          'Plan duration',
                          style: AppTextStyles.h2,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose how long your content plan runs',
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildDurationSelector(),
                        
                        const SizedBox(height: 28),

                        // === SECTION 2: Posts Per Day ===
                        Text(
                          'How often to post?',
                          style: AppTextStyles.h2,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Posts per day',
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        
                        // Frequency cards with embedded posting times
                        if (_pricingData != null)
                          ..._pricingData!.frequencies.map((freq) => 
                            _buildFrequencyCard(freq)),
                      ],
                    ),
                  ),
                ),

                // Bottom section with pricing summary
                _buildBottomSection(),
              ],
            ),
    );
  }

  Widget _buildDurationSelector() {
    if (_pricingData == null) return const SizedBox.shrink();
    
    return Row(
      children: _pricingData!.durations.map((duration) {
        final isSelected = _selectedDurationId == duration.id;
        final pricing = _pricingData!.getPrice(duration.id, _selectedFrequencyId);
        
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: duration != _pricingData!.durations.last ? 8 : 0,
            ),
            child: InkWell(
              onTap: () => setState(() => _selectedDurationId = duration.id),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary.withOpacity(0.1)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : AppColors.divider,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    if (duration.isFree)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'FREE TRIAL',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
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
                    const SizedBox(height: 2),
                    Text(
                      '${pricing?.totalPosts ?? 0} posts',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pricing?.priceFormatted ?? 'FREE',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: duration.isFree ? AppColors.success : AppColors.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFrequencyCard(FrequencyOption freq) {
    final isSelected = _selectedFrequencyId == freq.id;
    
    // Icon and color based on frequency
    IconData icon;
    Color color;
    switch (freq.id) {
      case 'light':
        icon = Icons.eco_outlined;
        color = Colors.green;
        break;
      case 'medium':
        icon = Icons.flash_on_outlined;
        color = Colors.orange;
        break;
      case 'heavy':
        icon = Icons.whatshot_outlined;
        color = Colors.red;
        break;
      default:
        icon = Icons.schedule;
        color = AppColors.primary;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => setState(() => _selectedFrequencyId = freq.id),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.08) : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? color : AppColors.divider,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          freq.name,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (freq.isPopular) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Best',
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${freq.postsPerDay} post${freq.postsPerDay > 1 ? 's' : ''} per day',
                      style: AppTextStyles.body.copyWith(
                        color: isSelected ? color : AppColors.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                    // Embedded posting times
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 12,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          freq.formattedPostingTimes,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Radio button
              Radio<String>(
                value: freq.id,
                groupValue: _selectedFrequencyId,
                onChanged: (value) => setState(() => _selectedFrequencyId = value!),
                activeColor: color,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomSection() {
    final pricing = _currentPricing;
    final duration = _currentDuration;
    final frequency = _currentFrequency;
    final isFree = pricing?.isFree ?? false;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Pricing summary
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isFree
                      ? [AppColors.success.withOpacity(0.1), AppColors.success.withOpacity(0.05)]
                      : [AppColors.primary.withOpacity(0.1), AppColors.primary.withOpacity(0.05)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isFree
                      ? AppColors.success.withOpacity(0.3)
                      : AppColors.primary.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${pricing?.totalPosts ?? 0} Posts',
                          style: AppTextStyles.h3.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${duration?.label ?? ''} • ${frequency?.postsPerDay ?? 0} post${(frequency?.postsPerDay ?? 0) > 1 ? 's' : ''}/day',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (isFree)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'FREE',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        )
                      else
                        Text(
                          pricing?.priceFormatted ?? '',
                          style: AppTextStyles.h3.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      if (!isFree)
                        Text(
                          'one-time',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Continue button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  final package = _createPackage();
                  
                  // Extract themes from AI strategy content_mix if available
                  List<String> contentThemes = List<String>.from(widget.themes);
                  if (contentThemes.isEmpty && widget.aiStrategy != null) {
                    final contentMix = widget.aiStrategy!['content_mix'] as Map<String, dynamic>?;
                    if (contentMix != null && contentMix.isNotEmpty) {
                      contentThemes = contentMix.keys.toList();
                    }
                  }
                  // Fallback themes if still empty
                  if (contentThemes.isEmpty) {
                    contentThemes = ['product_showcase', 'tips_tutorials', 'behind_scenes'];
                  }

                  // Navigate to premium payment or review based on whether it's from discovery flow
                  if (widget.discoveryInput != null) {
                    // From discovery flow - go to premium payment
                    // Extract persona context from discoveryInput for persona-aware AI prompts
                    final input = widget.discoveryInput!;
                    
                    // Extract content mix from AI strategy (percentage-based distribution)
                    Map<String, int>? contentMix;
                    if (widget.aiStrategy != null && widget.aiStrategy!['content_mix'] != null) {
                      contentMix = Map<String, int>.from(
                        (widget.aiStrategy!['content_mix'] as Map).map(
                          (key, value) => MapEntry(key.toString(), (value as num).toInt()),
                        ),
                      );
                    }
                    
                    context.push(
                      '/content-planning/premium-payment',
                      extra: {
                        'selectedProductIds': widget.selectedProductIds,
                        'goals': widget.goals,
                        'themes': contentThemes,
                        'duration': _selectedDurationId,
                        'frequency': _selectedFrequencyId,
                        'description': widget.description ?? input['user_intro'] ?? '',
                        'postingTimes': frequency?.postingTimes ?? ['19:00'],
                        'totalPosts': pricing?.totalPosts ?? 1,
                        'totalPrice': pricing?.price ?? 0.0,
                        'isFree': isFree,
                        'discoveryInput': widget.discoveryInput,
                        'aiStrategy': widget.aiStrategy,
                        'hasProducts': widget.hasProducts,
                        'productCount': widget.productCount,
                        'hasHostImages': widget.hasHostImages,
                        'hostImageCount': widget.hostImageCount,
                        // Content Mix Strategy (percentage-based distribution from AI)
                        'contentMix': contentMix,
                        // Discovery Flow Context (for persona-aware AI prompts)
                        'personaId': input['persona_id'],
                        'userIntro': input['user_intro'],
                        'successGoalId': input['success_goal_id'],
                        'comfortLevelId': input['comfort_level_id'],
                        'visualStyleId': input['visual_style_id'],
                      },
                    );
                  } else {
                    // Legacy flow - go to review
                    context.push(
                      '/content-planning/review',
                      extra: {
                        'selectedProductIds': widget.selectedProductIds,
                        'goals': widget.goals,
                        'themes': contentThemes,
                        'audience': 'General audience',
                        'times': frequency?.postingTimes ?? ['19:00'],
                        'package': package,
                        'price': pricing?.price ?? 0.0,
                        'isFreeTriel': isFree,
                        'currency': _pricingData?.currency ?? 'LAK',
                        'currencySymbol': _pricingData?.currencySymbol ?? '₭',
                      },
                    );
                  }
                },
                child: const Text('Review Plan →'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  ContentPackage _createPackage() {
    final pricing = _currentPricing;
    final duration = _currentDuration;
    final frequency = _currentFrequency;

    return ContentPackage(
      id: _selectedDurationId,
      name: '${duration?.label ?? ''} ${frequency?.name ?? ''}',
      icon: _selectedFrequencyId == 'light'
          ? '🌱'
          : _selectedFrequencyId == 'medium'
              ? '⚡'
              : '🔥',
      postsCount: pricing?.totalPosts ?? 0,
      durationDays: duration?.days ?? 0,
      description:
          '${frequency?.postsPerDay ?? 0} posts/day for ${duration?.days ?? 0} days',
      price: pricing?.priceFormatted ?? 'FREE',
      features: [
        '${pricing?.totalPosts ?? 0} AI-generated posts',
        '${duration?.label ?? ''} of content',
        'Best posting times',
        'Automated scheduling',
      ],
      isFree: pricing?.isFree ?? false,
      isPopular: pricing?.isPopular ?? false,
    );
  }

  Widget _buildProgressBar(int current, int total) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: List.generate(total, (index) {
          final isCompleted = index < current;
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: index < total - 1 ? 8 : 0),
              height: 4,
              decoration: BoxDecoration(
                color: isCompleted ? AppColors.primary : AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}
