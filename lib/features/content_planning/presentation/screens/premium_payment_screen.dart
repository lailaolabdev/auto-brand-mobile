import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';

/// Premium payment screen with modern UI
/// Designed to maximize conversion with trust signals and value presentation
class PremiumPaymentScreen extends StatefulWidget {
  final List<String> selectedProductIds;
  final List<String> goals;
  final List<String> themes;
  final String duration;
  final String frequency;
  final int totalPosts;
  final double totalPrice;
  final bool isFree;
  final List<String> postingTimes;
  final String? description;
  
  // Content Mix Strategy (percentage-based distribution from AI)
  final Map<String, int>? contentMix;
  
  // Discovery Flow Context (for persona-aware AI prompts)
  final String? personaId;        // personal_brand, product_sales, content_creator, local_business
  final String? userIntro;        // User's self-description
  final String? successGoalId;    // brand_awareness, drive_sales, build_authority, business_growth
  final String? comfortLevelId;   // love_camera, sometimes, behind_scenes
  final String? visualStyleId;    // clean_professional, bold_colorful, etc.

  const PremiumPaymentScreen({
    super.key,
    this.selectedProductIds = const [],
    required this.goals,
    required this.themes,
    required this.duration,
    required this.frequency,
    required this.totalPosts,
    required this.totalPrice,
    required this.isFree,
    required this.postingTimes,
    this.description,
    this.contentMix, // Percentage-based distribution from AI strategy
    // Discovery Flow Context
    this.personaId,
    this.userIntro,
    this.successGoalId,
    this.comfortLevelId,
    this.visualStyleId,
  });

  @override
  State<PremiumPaymentScreen> createState() => _PremiumPaymentScreenState();
}

class _PremiumPaymentScreenState extends State<PremiumPaymentScreen>
    with SingleTickerProviderStateMixin {
  String _selectedPaymentMethod = 'apple_pay';
  bool _isProcessing = false;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  String get _durationLabel {
    switch (widget.duration) {
      case '1_day':
        return '1 Day';
      case '3_days':
        return '3 Days';
      case '7_days':
        return '1 Week';
      case '1_month':
        return '1 Month';
      default:
        return widget.duration;
    }
  }

  double get _valuePrice {
    // Show a higher "value" price to display savings
    return widget.totalPrice * 2.5;
  }

  int get _savingsPercent {
    if (widget.isFree) return 100;
    return (((_valuePrice - widget.totalPrice) / _valuePrice) * 100).round();
  }

  Future<void> _processPayment() async {
    setState(() => _isProcessing = true);

    try {
      // TODO: Integrate with actual payment gateway
      await Future.delayed(const Duration(seconds: 2));

      if (mounted) {
        // Navigate to generating screen with all required data (now includes persona context AND content mix)
        context.go('/content-planning/generating', extra: {
          'selectedProductIds': widget.selectedProductIds,
          'goals': widget.goals,
          'themes': widget.themes,
          'duration': widget.duration,
          'frequency': widget.frequency,
          'postingTimes': widget.postingTimes,
          'totalPosts': widget.totalPosts,
          'totalPrice': widget.totalPrice,
          'isFree': widget.isFree,
          'description': widget.description,
          // Content Mix Strategy (percentage-based distribution from AI)
          if (widget.contentMix != null) 'contentMix': widget.contentMix,
          // Discovery Flow Context (for persona-aware AI prompts)
          'personaId': widget.personaId,
          'userIntro': widget.userIntro,
          'successGoalId': widget.successGoalId,
          'comfortLevelId': widget.comfortLevelId,
          'visualStyleId': widget.visualStyleId,
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Payment failed. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: CustomScrollView(
        slivers: [
          // Custom App Bar
          SliverAppBar(
            expandedHeight: 0,
            floating: false,
            pinned: true,
            backgroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
              onPressed: () => context.pop(),
            ),
            title: Text(
              'Complete Your Order',
              style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
            ),
            centerTitle: true,
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Value card
                  _buildValueCard(),
                  const SizedBox(height: 24),

                  // What's included
                  _buildIncludedSection(),
                  const SizedBox(height: 24),

                  // Payment methods
                  _buildPaymentMethods(),
                  const SizedBox(height: 24),

                  // Trust signals
                  _buildTrustSignals(),
                  const SizedBox(height: 100), // Space for bottom button
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: _buildPayButton(),
    );
  }

  Widget _buildValueCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF10B981).withValues(alpha: 0.1),
            const Color(0xFF059669).withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          // Header with savings badge
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.15),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.local_fire_department, color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        widget.isFree ? 'FREE TRIAL' : 'SAVE $_savingsPercent%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Plan details
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text('🎯', style: TextStyle(fontSize: 32)),
                    const SizedBox(width: 8),
                    Text(
                      '${widget.totalPosts}',
                      style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Posts',
                      style: AppTextStyles.h3.copyWith(
                        color: const Color(0xFF10B981),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Text(
                  'for $_durationLabel',
                  style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),

                // Price display
                if (!widget.isFree) ...[
                  Text(
                    '${NumberFormat('#,###').format(_valuePrice.round())} ₭',
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.isFree
                          ? 'FREE'
                          : '${NumberFormat('#,###').format(widget.totalPrice.round())} ₭',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: widget.isFree ? const Color(0xFF10B981) : AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncludedSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What\'s Included',
            style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          _buildIncludedItem(Icons.image_outlined, '${widget.totalPosts} AI-Generated Images'),
          _buildIncludedItem(Icons.edit_note, '${widget.totalPosts} Engaging Captions'),
          _buildIncludedItem(Icons.schedule, 'Automated Posting Schedule'),
          _buildIncludedItem(Icons.refresh, '3 Regenerations per Post'),
          _buildIncludedItem(Icons.auto_awesome, 'AI Content Optimization'),
          _buildIncludedItem(Icons.support_agent, '24/7 Support'),
        ],
      ),
    );
  }

  Widget _buildIncludedItem(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: const Color(0xFF10B981), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: AppTextStyles.body),
          ),
          const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 20),
        ],
      ),
    );
  }

  Widget _buildPaymentMethods() {
    if (widget.isFree) {
      // Skip payment methods for free trials
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Payment Method',
            style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),

          _buildPaymentOption(
            'apple_pay',
            '🍎',
            'Apple Pay',
            'Fast & Secure',
            isRecommended: true,
          ),

          _buildPaymentOption(
            'card',
            '💳',
            'Credit / Debit Card',
            'Visa, Mastercard, JCB',
          ),

          _buildPaymentOption(
            'bcel',
            '🏦',
            'BCEL One',
            'Laos Mobile Banking',
          ),

          _buildPaymentOption(
            'ldb',
            '🏛️',
            'LDB Bank',
            'Laos Development Bank',
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentOption(
    String id,
    String emoji,
    String title,
    String subtitle, {
    bool isRecommended = false,
  }) {
    final isSelected = _selectedPaymentMethod == id;

    return GestureDetector(
      onTap: () => setState(() => _selectedPaymentMethod = id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withValues(alpha: 0.05) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (isRecommended) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Recommended',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    subtitle,
                    style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? AppColors.primary : Colors.transparent,
                border: Border.all(
                  color: isSelected ? AppColors.primary : Colors.grey.shade400,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrustSignals() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.verified_user, color: Colors.green.shade700, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '100% Satisfaction Guarantee',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade800,
                      ),
                    ),
                    Text(
                      'Not happy? Get a full refund within 7 days.',
                      style: AppTextStyles.small.copyWith(color: Colors.green.shade700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildTrustBadge(Icons.lock_outline, 'SSL Secure'),
              _buildTrustBadge(Icons.support_agent, '24/7 Support'),
              _buildTrustBadge(Icons.cancel_outlined, 'Cancel Anytime'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrustBadge(IconData icon, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.green.shade600, size: 20),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTextStyles.small.copyWith(
            color: Colors.green.shade700,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildPayButton() {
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Price summary row
            if (!widget.isFree)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total', style: AppTextStyles.body),
                    Text(
                      '${NumberFormat('#,###').format(widget.totalPrice.round())} ₭',
                      style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),

            // Pay button
            GestureDetector(
              onTapDown: (_) => _animationController.forward(),
              onTapUp: (_) => _animationController.reverse(),
              onTapCancel: () => _animationController.reverse(),
              onTap: _isProcessing ? null : _processPayment,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: widget.isFree
                          ? [const Color(0xFF10B981), const Color(0xFF059669)]
                          : [AppColors.primary, const Color(0xFF4338CA)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: (widget.isFree ? const Color(0xFF10B981) : AppColors.primary)
                            .withValues(alpha: 0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _isProcessing
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(Colors.white),
                            ),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              widget.isFree ? Icons.rocket_launch : Icons.payment,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.isFree
                                  ? '✨ Start Free Trial'
                                  : '💳 Pay ${NumberFormat('#,###').format(widget.totalPrice.round())} ₭',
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
            ),

            const SizedBox(height: 8),
            Text(
              widget.isFree
                  ? 'No credit card required'
                  : 'Secured with 256-bit SSL encryption',
              style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
