import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/models/plan_discovery_model.dart';
import '../../data/models/brand_setup_model.dart';
import '../../data/repositories/plan_discovery_repository.dart';
import '../../data/repositories/brand_setup_repository.dart';

/// AI-Guided Content Plan Discovery Screen
/// A step-by-step wizard that asks simple questions to generate a personalized strategy
/// Includes smart prompts that check asset requirements based on user selections
class GuidedDiscoveryScreen extends StatefulWidget {
  const GuidedDiscoveryScreen({super.key});

  @override
  State<GuidedDiscoveryScreen> createState() => _GuidedDiscoveryScreenState();
}

class _GuidedDiscoveryScreenState extends State<GuidedDiscoveryScreen>
    with TickerProviderStateMixin {
  final PlanDiscoveryRepository _discoveryRepository = PlanDiscoveryRepository();
  final BrandSetupRepository _brandSetupRepository = BrandSetupRepository();
  final PageController _pageController = PageController();
  final TextEditingController _introController = TextEditingController();

  // Data
  PlanDiscoveryOptions? _options;
  BrandSetupStatus? _brandStatus;
  bool _isLoading = true;
  String? _error;

  // User selections
  String? _selectedPersonaId;
  String? _selectedGoalId;
  String? _selectedComfortId;
  String? _selectedStyleId;
  List<String> _selectedProductIds = [];

  // Current step (0-4)
  int _currentStep = 0;
  final int _totalSteps = 5;

  // Animation controllers
  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeController.forward();
    _loadData();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _introController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      // Load both discovery options and brand status in parallel
      final results = await Future.wait([
        _discoveryRepository.getDiscoveryOptions(),
        _brandSetupRepository.getSetupStatus(),
      ]);

      if (mounted) {
        setState(() {
          _options = results[0] as PlanDiscoveryOptions;
          _brandStatus = results[1] as BrandSetupStatus;
          _isLoading = false;
        });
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

  void _nextStep() async {
    if (_currentStep < _totalSteps - 1) {
      // Validate current step
      if (!_validateCurrentStep()) return;

      // Check for smart prompts after certain steps
      final shouldProceed = await _checkSmartPrompts();
      if (!shouldProceed) return;

      setState(() => _currentStep++);
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _generateStrategy();
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
      _pageController.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      context.pop();
    }
  }

  /// Check for smart prompts based on user selections
  /// SMART LOGIC: Only show relevant prompts based on persona type
  /// AUTO-NAVIGATE: After adding assets, automatically proceed to next step
  Future<bool> _checkSmartPrompts() async {
    // After persona selection (step 0)
    if (_currentStep == 0) {
      // PRODUCT SELLERS & LOCAL BUSINESS: Need products
      if ((_selectedPersonaId == 'product_sales' || _selectedPersonaId == 'local_business') &&
          _brandStatus?.hasProducts != true) {
        final result = await _showSmartPrompt(
          emoji: '📦',
          title: 'Add Products for Better Results',
          message: _selectedPersonaId == 'product_sales'
              ? 'You selected "Selling Products" - AI needs your product info to create accurate, compelling content with real prices and features.'
              : 'You selected "Local Business" - Adding your products/services helps AI create content that drives sales.',
          primaryAction: 'Add Products Now',
          secondaryAction: 'Continue Without',
        );
        if (result == 'primary') {
          if (mounted) {
            final added = await context.push('/products/new');
            if (added == true) {
              // Refresh brand status
              final newStatus = await _brandSetupRepository.getSetupStatus();
              setState(() => _brandStatus = newStatus);
              // AUTO-NAVIGATE: Proceed to next step after successful upload
              return true; // Continue to next step
            }
          }
          return false; // Stay on current step if cancelled
        }
      }
      
      // PERSONAL BRAND & CONTENT CREATORS: Need host images (strongly recommended)
      if ((_selectedPersonaId == 'personal_brand' || _selectedPersonaId == 'content_creator') &&
          _brandStatus?.hasHostImages != true) {
        final result = await _showSmartPrompt(
          emoji: '👤',
          title: _selectedPersonaId == 'personal_brand' 
              ? 'Add Your Photos' 
              : 'Add Creator Photos',
          message: _selectedPersonaId == 'personal_brand'
              ? 'Personal branding works best with YOUR face! Adding photos helps AI create authentic content featuring you as the brand.'
              : 'Content creators need to be seen! Your photos help AI create engaging content that builds your audience connection.',
          primaryAction: 'Add Photos Now',
          secondaryAction: 'Skip for Now',
        );
        if (result == 'primary') {
          if (mounted) {
            final added = await context.push('/host-images');
            if (added == true) {
              // Refresh brand status
              final newStatus = await _brandSetupRepository.getSetupStatus();
              setState(() => _brandStatus = newStatus);
              // AUTO-NAVIGATE: Proceed to next step after successful upload
              return true; // Continue to next step
            }
          }
          return false; // Stay on current step if cancelled
        }
      }
    }

    // After comfort level selection (step 3)
    if (_currentStep == 3) {
      // For camera-comfortable users who selected personal brand or content creator but don't have photos
      final needsPhotosForComfort = (_selectedComfortId == 'love_camera' || _selectedComfortId == 'sometimes') &&
          _brandStatus?.hasHostImages != true;
      
      // Skip if they already were prompted at step 0 (personal brand / content creator)
      final alreadyPromptedForPhotos = _selectedPersonaId == 'personal_brand' || 
          _selectedPersonaId == 'content_creator';
      
      if (needsPhotosForComfort && !alreadyPromptedForPhotos) {
        final result = await _showSmartPrompt(
          emoji: _selectedComfortId == 'love_camera' ? '📸' : '🤳',
          title: _selectedComfortId == 'love_camera' 
              ? 'Add Your Photos' 
              : 'Optional: Add Your Photos',
          message: _selectedComfortId == 'love_camera'
              ? 'You love being on camera! Adding your photos helps AI create personalized content featuring you.'
              : 'Adding some photos can help AI create a nice mix of personal and business content.',
          primaryAction: 'Add Photos',
          secondaryAction: _selectedComfortId == 'love_camera' ? 'Continue Without' : 'Skip for Now',
        );
        if (result == 'primary') {
          if (mounted) {
            final added = await context.push('/host-images');
            if (added == true) {
              // Refresh brand status
              final newStatus = await _brandSetupRepository.getSetupStatus();
              setState(() => _brandStatus = newStatus);
              // AUTO-NAVIGATE: Proceed to next step after successful upload
              return true; // Continue to next step
            }
          }
          return false; // Stay on current step if cancelled
        }
      }
    }

    return true;
  }

  Future<String?> _showSmartPrompt({
    required String emoji,
    required String title,
    required String message,
    required String primaryAction,
    required String secondaryAction,
  }) async {
    return await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              Text(emoji, style: const TextStyle(fontSize: 48)),
              const SizedBox(height: 16),
              Text(
                title,
                style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, 'primary'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(primaryAction),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context, 'secondary'),
                child: Text(secondaryAction),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _validateCurrentStep() {
    switch (_currentStep) {
      case 0:
        if (_selectedPersonaId == null) {
          AppSnackBar.showError(context, 'Please select who you are');
          return false;
        }
        return true;
      case 1:
        if (_introController.text.trim().isEmpty) {
          AppSnackBar.showError(context, 'Please tell us about yourself');
          return false;
        }
        return true;
      case 2:
        if (_selectedGoalId == null) {
          AppSnackBar.showError(context, 'Please select your goal');
          return false;
        }
        return true;
      case 3:
        if (_selectedComfortId == null) {
          AppSnackBar.showError(context, 'Please select your comfort level');
          return false;
        }
        return true;
      case 4:
        if (_selectedStyleId == null) {
          AppSnackBar.showError(context, 'Please select a visual style');
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  Future<void> _generateStrategy() async {
    if (!_validateCurrentStep()) return;

    // Convert products to ProductInfo for AI context
    final productInfoList = (_brandStatus?.products ?? []).map((p) => ProductInfo(
      id: p.id,
      name: p.name,
      imageUrl: p.imageUrl,
      price: p.price,
      category: p.category,
    )).toList();

    // Build full discovery input with all context
    final input = PlanDiscoveryInputFull(
      personaId: _selectedPersonaId!,
      userIntro: _introController.text.trim(),
      successGoalId: _selectedGoalId!,
      comfortLevelId: _selectedComfortId!,
      visualStyleId: _selectedStyleId!,
      // Include asset context
      hasProducts: _brandStatus?.hasProducts ?? false,
      productCount: _brandStatus?.productCount ?? 0,
      selectedProductIds: _selectedProductIds,
      hasHostImages: _brandStatus?.hasHostImages ?? false,
      hostImageCount: _brandStatus?.hostImageCount ?? 0,
      hasLogo: _brandStatus?.hasLogo ?? false,
      // Product details for AI context
      products: productInfoList,
    );

    // Navigate to strategy screen with full input
    context.push('/content-planning/strategy', extra: {
      'input': input,
      'options': _options,
      'brandStatus': _brandStatus,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: _isLoading
            ? _buildLoading()
            : _error != null
                ? _buildError()
                : _buildContent(),
      ),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            'Loading...',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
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
          TextButton(
            onPressed: () {
              setState(() {
                _isLoading = true;
                _error = null;
              });
              _loadData();
            },
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        // Header with progress
        _buildHeader(),

        // Asset status banner (if relevant)
        _buildAssetStatusBanner(),

        // Page content
        Expanded(
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildPersonaStep(),
              _buildIntroStep(),
              _buildGoalStep(),
              _buildComfortStep(),
              _buildStyleStep(),
            ],
          ),
        ),

        // Navigation buttons
        _buildNavigation(),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Back button and title
          Row(
            children: [
              IconButton(
                onPressed: _previousStep,
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
              ),
              Expanded(
                child: Text(
                  _getStepTitle(),
                  style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 48), // Balance the back button
            ],
          ),

          const SizedBox(height: 8),

          // Progress indicator
          Row(
            children: List.generate(_totalSteps, (index) {
              final isActive = index <= _currentStep;
              final isCurrent = index == _currentStep;
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(right: index < _totalSteps - 1 ? 4 : 0),
                  height: 4,
                  decoration: BoxDecoration(
                    color: isActive
                        ? (isCurrent ? AppColors.primary : AppColors.primary.withValues(alpha: 0.5))
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  /// Shows asset status relevant to current step
  Widget _buildAssetStatusBanner() {
    if (_brandStatus == null) return const SizedBox.shrink();

    // Show products status for product sellers
    if (_currentStep == 0 && _selectedPersonaId == 'product_sales' && _brandStatus!.hasProducts) {
      return _buildStatusBanner(
        icon: Icons.check_circle,
        color: AppColors.success,
        message: '${_brandStatus!.productCount} products ready for content',
      );
    }

    // Show host images status on comfort step
    if (_currentStep == 3 && _brandStatus!.hasHostImages) {
      return _buildStatusBanner(
        icon: Icons.check_circle,
        color: AppColors.success,
        message: '${_brandStatus!.hostImageCount} photos ready for AI',
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildStatusBanner({
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.body.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }

  String _getStepTitle() {
    switch (_currentStep) {
      case 0:
        return 'Who Are You?';
      case 1:
        return 'About You';
      case 2:
        return 'Your Dream';
      case 3:
        return 'Your Style';
      case 4:
        return 'Visual Vibe';
      default:
        return '';
    }
  }

  // ========== STEP 1: PERSONA ==========
  Widget _buildPersonaStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What best describes you?',
            style: AppTextStyles.h2,
          ),
          const SizedBox(height: 8),
          Text(
            'This helps us tailor your content strategy',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Persona cards
          ...(_options?.personas ?? []).map((persona) => _buildPersonaCard(persona)),
        ],
      ),
    );
  }

  Widget _buildPersonaCard(PlanPersona persona) {
    final isSelected = _selectedPersonaId == persona.id;
    
    // Check if this persona needs assets
    String? assetHint;
    if (persona.id == 'product_sales' && _brandStatus?.hasProducts != true) {
      assetHint = 'You\'ll need products to get the best results';
    }

    return GestureDetector(
      onTap: () => setState(() => _selectedPersonaId = persona.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withValues(alpha: 0.05) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(persona.emoji, style: const TextStyle(fontSize: 28)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        persona.title,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isSelected ? AppColors.primary : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        persona.subtitle,
                        style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, color: Colors.white, size: 16),
                  ),
              ],
            ),
            if (assetHint != null && isSelected) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, color: Colors.amber.shade700, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        assetHint,
                        style: AppTextStyles.small.copyWith(color: Colors.amber.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ========== STEP 2: INTRO ==========
  Widget _buildIntroStep() {
    final selectedPersona = _options?.personas
        .where((p) => p.id == _selectedPersonaId)
        .firstOrNull;
    
    // Character count for feedback
    final charCount = _introController.text.length;
    final isGoodLength = charCount >= 50;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tell me about yourself',
            style: AppTextStyles.h2,
          ),
          const SizedBox(height: 8),
          Text(
            'Describe who you are and what you do. The more detail, the better AI understands you!',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Large text input with character counter
          TextField(
            controller: _introController,
            minLines: 5,
            maxLines: 10,
            maxLength: 500,
            onChanged: (_) => setState(() {}), // Update character count
            decoration: InputDecoration(
              hintText: _getIntroHintText(selectedPersona),
              hintStyle: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary.withOpacity(0.7),
              ),
              hintMaxLines: 5,
              filled: true,
              fillColor: Colors.grey.shade50,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: AppColors.primary, width: 2),
              ),
              contentPadding: const EdgeInsets.all(16),
              counterStyle: AppTextStyles.small.copyWith(
                color: isGoodLength ? AppColors.success : AppColors.textSecondary,
              ),
            ),
            style: AppTextStyles.body,
          ),

          // Character count feedback
          if (charCount > 0 && charCount < 50) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.info_outline, color: Colors.amber.shade700, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Add more detail for better AI results (${50 - charCount} more chars recommended)',
                  style: AppTextStyles.small.copyWith(color: Colors.amber.shade700),
                ),
              ],
            ),
          ],

          if (isGoodLength) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.check_circle, color: AppColors.success, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Great! This will help AI create accurate content',
                  style: AppTextStyles.small.copyWith(color: AppColors.success),
                ),
              ],
            ),
          ],

          const SizedBox(height: 16),

          // Helper text with tips
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.lightbulb_outline, color: Colors.blue.shade700, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tips for better AI results:',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: Colors.blue.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildTip('Mention your industry or niche'),
                _buildTip('Include your target audience'),
                _buildTip('Add any unique selling points'),
                _buildTip('Share your experience or achievements'),
              ],
            ),
          ),

          // Show available products if product seller
          if (_selectedPersonaId == 'product_sales' && _brandStatus?.hasProducts == true) ...[
            const SizedBox(height: 24),
            Text(
              'Your Products',
              style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.inventory_2, color: AppColors.success, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${_brandStatus!.productCount} products will be used by AI',
                      style: AppTextStyles.body.copyWith(color: AppColors.success),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Show host images status for personal brand
          if (_selectedPersonaId == 'personal_brand' && _brandStatus?.hasHostImages == true) ...[
            const SizedBox(height: 24),
            Text(
              'Your Photos',
              style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.person, color: AppColors.success, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${_brandStatus!.hostImageCount} photos ready for personalized content',
                      style: AppTextStyles.body.copyWith(color: AppColors.success),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Get persona-specific hint text for the intro field
  String _getIntroHintText(PlanPersona? persona) {
    switch (persona?.id) {
      case 'personal_brand':
        return 'Example: I am a CEO of a food tech company called APPZAP. We provide digital solutions for restaurants and the agricultural supply chain. My expertise is in technology and business strategy. I want to share my journey and insights about building startups in Laos.';
      case 'product_sales':
        return 'Example: I run an online shop selling organic skincare products. Our products are made from natural Lao ingredients. We target health-conscious women aged 25-45 who care about natural beauty.';
      case 'content_creator':
        return 'Example: I create content about Lao food and travel. I have 50K followers on Facebook and Instagram. My audience loves authentic Lao experiences and hidden gems around the country.';
      case 'local_business':
        return 'Example: I own a coffee shop in Vientiane called "Lao Beans". We serve specialty Lao coffee and homemade pastries. Our customers are young professionals and tourists looking for quality coffee.';
      default:
        return 'E.g., I\'m the CEO of a tech company specializing in food delivery...';
    }
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 32, bottom: 4),
      child: Row(
        children: [
          Icon(Icons.check, color: Colors.blue.shade600, size: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.small.copyWith(color: Colors.blue.shade700),
            ),
          ),
        ],
      ),
    );
  }

  // ========== STEP 3: GOAL ==========
  Widget _buildGoalStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What would success look like?',
            style: AppTextStyles.h2,
          ),
          const SizedBox(height: 8),
          Text(
            'Pick the one that excites you the most',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Goal cards
          ...(_options?.successGoals ?? []).map((goal) => _buildGoalCard(goal)),
        ],
      ),
    );
  }

  Widget _buildGoalCard(PlanSuccessGoal goal) {
    final isSelected = _selectedGoalId == goal.id;

    return GestureDetector(
      onTap: () => setState(() => _selectedGoalId = goal.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.1),
                    AppColors.primary.withValues(alpha: 0.05),
                  ],
                )
              : null,
          color: isSelected ? null : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(goal.emoji, style: const TextStyle(fontSize: 32)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    goal.title,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isSelected ? AppColors.primary : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    goal.subtitle,
                    style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  // ========== STEP 4: COMFORT LEVEL ==========
  Widget _buildComfortStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How comfortable are you on camera?',
            style: AppTextStyles.h2,
          ),
          const SizedBox(height: 8),
          Text(
            'This affects the type of images we create for you',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Comfort level cards
          ...(_options?.comfortLevels ?? []).map((level) => _buildComfortCard(level)),
        ],
      ),
    );
  }

  Widget _buildComfortCard(PlanComfortLevel level) {
    final isSelected = _selectedComfortId == level.id;
    
    // Check if this comfort level benefits from host images
    String? assetHint;
    if ((level.id == 'love_camera' || level.id == 'sometimes') && 
        _brandStatus?.hasHostImages == true) {
      assetHint = '✓ Your ${_brandStatus!.hostImageCount} photos will be used';
    }

    return GestureDetector(
      onTap: () => setState(() => _selectedComfortId = level.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withValues(alpha: 0.05) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Text(level.emoji, style: const TextStyle(fontSize: 40)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        level.title,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isSelected ? AppColors.primary : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        level.subtitle,
                        style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, color: Colors.white, size: 16),
                  ),
              ],
            ),
            if (assetHint != null && isSelected) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.image, color: AppColors.success, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        assetHint,
                        style: AppTextStyles.small.copyWith(color: AppColors.success),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ========== STEP 5: VISUAL STYLE ==========
  Widget _buildStyleStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Which visual style feels like you?',
            style: AppTextStyles.h2,
          ),
          const SizedBox(height: 8),
          Text(
            'Pick the aesthetic that matches your brand',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Visual style grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: _options?.visualStyles.length ?? 0,
            itemBuilder: (context, index) {
              final style = _options!.visualStyles[index];
              return _buildStyleCard(style);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStyleCard(PlanVisualStyle style) {
    final isSelected = _selectedStyleId == style.id;

    return GestureDetector(
      onTap: () => setState(() => _selectedStyleId = style.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade200,
            width: isSelected ? 3 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Preview image
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (style.previewImageUrl != null)
                      CachedNetworkImage(
                        imageUrl: style.previewImageUrl!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: Colors.grey.shade200,
                          child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                        errorWidget: (context, url, error) => Container(
                          color: Colors.grey.shade200,
                          child: Icon(Icons.image, color: Colors.grey.shade400),
                        ),
                      )
                    else
                      Container(
                        color: Colors.grey.shade200,
                        child: Center(
                          child: Text(style.emoji, style: const TextStyle(fontSize: 40)),
                        ),
                      ),
                    if (isSelected)
                      Container(
                        color: AppColors.primary.withValues(alpha: 0.3),
                        child: const Center(
                          child: Icon(Icons.check_circle, color: Colors.white, size: 40),
                        ),
                      ),
                  ],
                ),
              ),

              // Label
              Container(
                padding: const EdgeInsets.all(10),
                color: isSelected ? AppColors.primary : Colors.white,
                child: Column(
                  children: [
                    Text(
                      style.title,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      style.subtitle,
                      style: AppTextStyles.small.copyWith(
                        color: isSelected ? Colors.white70 : AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========== NAVIGATION ==========
  Widget _buildNavigation() {
    final isLastStep = _currentStep == _totalSteps - 1;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: ElevatedButton(
          onPressed: _nextStep,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                isLastStep ? 'See My Strategy' : 'Continue',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isLastStep ? Icons.auto_awesome : Icons.arrow_forward,
                color: Colors.white,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
