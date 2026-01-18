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
  String? _selectedTopLevelPersonaId; // NEW: "personal" or "business" (step 1)
  String? _selectedPersonaId;          // The actual sub-persona selected (step 2)
  String? _selectedGoalId;
  String? _selectedComfortId;
  String? _selectedStyleId;
  List<String> _selectedProductIds = [];
  String? _selectedIndustryId;
  String? _selectedToneId;
  bool _useLogoAsWatermark = true; // Default to use logo
  bool _isAutoFilled = false; // Track if intro was auto-filled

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
        final options = results[0] as PlanDiscoveryOptions;
        final brandStatus = results[1] as BrandSetupStatus;
        
        setState(() {
          _options = options;
          _brandStatus = brandStatus;
          _isLoading = false;
          
          // Auto-fill from brand settings
          _autoFillFromBrand(brandStatus, options);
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
  
  /// Auto-fill fields from brand settings
  void _autoFillFromBrand(BrandSetupStatus brandStatus, PlanDiscoveryOptions options) {
    final brandInfo = brandStatus.brandInfo;
    if (brandInfo == null) return;
    
    // Auto-fill description/intro
    if (brandInfo.hasDescription && _introController.text.isEmpty) {
      _introController.text = brandInfo.description;
      _isAutoFilled = true;
    }
    
    // Auto-select industry if matches
    if (brandInfo.hasIndustry) {
      final matchingIndustry = options.industries
          .where((i) => i.id == brandInfo.industry || i.name.toLowerCase() == brandInfo.industry.toLowerCase())
          .firstOrNull;
      if (matchingIndustry != null) {
        _selectedIndustryId = matchingIndustry.id;
      }
    }
    
    // Auto-select tone if matches
    if (brandInfo.hasTone) {
      final matchingTone = options.brandTones
          .where((t) => t.id == brandInfo.tone || t.name.toLowerCase() == brandInfo.tone.toLowerCase())
          .firstOrNull;
      if (matchingTone != null) {
        _selectedToneId = matchingTone.id;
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
              ? 'You selected "E-commerce & Retail" - AI needs your product info to create accurate, compelling content with real prices and features.'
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
      // NOTE: business_brand does NOT need host images (company-focused, not individual)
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
      
      // BUSINESS BRAND: Recommend adding logo (brand-focused)
      if (_selectedPersonaId == 'business_brand' && _brandStatus?.hasLogo != true) {
        final result = await _showSmartPrompt(
          emoji: '🏢',
          title: 'Add Your Company Logo',
          message: 'Business branding works best with your company logo prominently featured! Your logo will be integrated into AI-generated content to build brand recognition.',
          primaryAction: 'Add Logo Now',
          secondaryAction: 'Skip for Now',
        );
        if (result == 'primary') {
          if (mounted) {
            final added = await context.push('/brand-edit');
            if (added == true) {
              // Refresh brand status
              final newStatus = await _brandSetupRepository.getSetupStatus();
              setState(() => _brandStatus = newStatus);
              return true;
            }
          }
          return false;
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
        // 2-step persona validation
        final hasTopLevelPersonas = (_options?.topLevelPersonas ?? []).isNotEmpty;
        if (hasTopLevelPersonas) {
          // Step 1: Top-level selection required
          if (_selectedTopLevelPersonaId == null) {
            AppSnackBar.showError(context, 'Please select Personal or Business');
            return false;
          }
          // Step 2: Sub-persona selection required
          if (_selectedPersonaId == null) {
            AppSnackBar.showError(context, 'Please select your specific type');
            return false;
          }
        } else {
          // Fallback: flat persona selection
          if (_selectedPersonaId == null) {
            AppSnackBar.showError(context, 'Please select who you are');
            return false;
          }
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
      // Brand profile context for AI
      industryId: _selectedIndustryId,
      toneId: _selectedToneId,
      useLogoAsWatermark: _useLogoAsWatermark,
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

  // ========== STEP 1: PERSONA (2-STEP SELECTION) ==========
  Widget _buildPersonaStep() {
    // Check if we have top-level personas (new 2-step flow)
    final hasTopLevelPersonas = (_options?.topLevelPersonas ?? []).isNotEmpty;
    
    if (!hasTopLevelPersonas) {
      // Fallback to old flat list
      return _buildFlatPersonaStep();
    }
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step 1: Choose Personal or Business
          if (_selectedTopLevelPersonaId == null) ...[
            Text(
              'What type of brand are you building?',
              style: AppTextStyles.h2,
            ),
            const SizedBox(height: 8),
            Text(
              'This determines your content strategy approach',
              style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),

            // Top-level persona cards (Personal vs Business)
            ...(_options?.topLevelPersonas ?? []).map((persona) => _buildTopLevelPersonaCard(persona)),
          ]
          // Step 2: Choose specific sub-persona
          else ...[
            // Back to step 1 button
            GestureDetector(
              onTap: () => setState(() {
                _selectedTopLevelPersonaId = null;
                _selectedPersonaId = null;
              }),
              child: Row(
                children: [
                  Icon(Icons.arrow_back_ios, size: 16, color: AppColors.primary),
                  const SizedBox(width: 4),
                  Text(
                    'Change type',
                    style: AppTextStyles.body.copyWith(color: AppColors.primary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            Text(
              _selectedTopLevelPersonaId == 'personal' 
                  ? 'What kind of personal brand?'
                  : 'What type of business?',
              style: AppTextStyles.h2,
            ),
            const SizedBox(height: 8),
            Text(
              'Choose the option that best matches your situation',
              style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),

            // Sub-persona cards
            ..._getSubPersonasForSelection().map((persona) => _buildPersonaCard(persona)),
          ],
        ],
      ),
    );
  }
  
  /// Get sub-personas for the selected top-level persona
  List<PlanPersona> _getSubPersonasForSelection() {
    if (_selectedTopLevelPersonaId == null || _options == null) return [];
    
    final topLevel = _options!.topLevelPersonas
        .where((p) => p.id == _selectedTopLevelPersonaId)
        .firstOrNull;
    
    return topLevel?.subPersonas ?? [];
  }
  
  /// Build top-level persona card (Personal vs Business)
  Widget _buildTopLevelPersonaCard(PlanPersona persona) {
    final isSelected = _selectedTopLevelPersonaId == persona.id;
    
    return GestureDetector(
      onTap: () => setState(() => _selectedTopLevelPersonaId = persona.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withValues(alpha: 0.08) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade200,
            width: isSelected ? 2.5 : 1.5,
          ),
          boxShadow: isSelected 
              ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.15), blurRadius: 12, offset: const Offset(0, 4))]
              : null,
        ),
        child: Row(
          children: [
            // Large emoji/icon
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.15)
                    : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? AppColors.primary.withValues(alpha: 0.3) : Colors.grey.shade200,
                ),
              ),
              child: Center(
                child: Text(persona.emoji, style: const TextStyle(fontSize: 36)),
              ),
            ),
            const SizedBox(width: 16),
            // Title and subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    persona.title,
                    style: AppTextStyles.h3.copyWith(
                      color: isSelected ? AppColors.primary : AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    persona.subtitle,
                    style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                  ),
                  if (persona.description != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      persona.description!,
                      style: AppTextStyles.small.copyWith(color: AppColors.textSecondary.withValues(alpha: 0.8)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 18),
              ),
          ],
        ),
      ),
    );
  }
  
  /// Fallback: Old flat persona selection (for backward compatibility)
  Widget _buildFlatPersonaStep() {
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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tell me about yourself',
            style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'The more detail, the better AI understands you!',
            style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          // Auto-fill indicator (compact)
          if (_isAutoFilled)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, color: AppColors.primary, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'Auto-filled from your brand profile',
                    style: AppTextStyles.small.copyWith(color: AppColors.primary, fontWeight: FontWeight.w500),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _introController.clear();
                        _isAutoFilled = false;
                      });
                    },
                    child: Text('Clear', style: AppTextStyles.small.copyWith(color: AppColors.primary)),
                  ),
                ],
              ),
            ),

          // Text input with character counter
          TextField(
            controller: _introController,
            minLines: 4,
            maxLines: 8,
            maxLength: 500,
            onChanged: (_) => setState(() {
              _isAutoFilled = false;
            }),
            decoration: InputDecoration(
              hintText: _getIntroHintText(selectedPersona),
              hintStyle: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary.withOpacity(0.6),
                fontSize: 13,
              ),
              hintMaxLines: 4,
              filled: true,
              fillColor: Colors.grey.shade50,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.primary, width: 2),
              ),
              contentPadding: const EdgeInsets.all(14),
              counterStyle: AppTextStyles.small.copyWith(
                color: isGoodLength ? AppColors.success : AppColors.textSecondary,
              ),
            ),
            style: AppTextStyles.body.copyWith(fontSize: 14),
          ),

          // Compact character feedback
          if (charCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(
                    isGoodLength ? Icons.check_circle : Icons.info_outline,
                    color: isGoodLength ? AppColors.success : Colors.amber.shade700,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isGoodLength 
                        ? 'Great! This will help AI create accurate content'
                        : 'Add more detail (${50 - charCount} more chars)',
                    style: AppTextStyles.small.copyWith(
                      color: isGoodLength ? AppColors.success : Colors.amber.shade700,
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 20),
          
          // Industry & Tone Selectors (compact row)
          _buildIndustryToneSelector(),

          const SizedBox(height: 16),

          // Compact asset status row
          _buildCompactAssetStatus(),
          
          // Logo usage option (for personal branding)
          if (_brandStatus?.hasLogo == true) ...[
            const SizedBox(height: 16),
            _buildLogoUsageOption(),
          ],
        ],
      ),
    );
  }
  
  /// Build compact asset status indicators
  Widget _buildCompactAssetStatus() {
    final List<Widget> indicators = [];
    
    // Products indicator for product sellers
    if (_selectedPersonaId == 'product_sales' && _brandStatus?.hasProducts == true) {
      indicators.add(_buildAssetChip(
        Icons.inventory_2,
        '${_brandStatus!.productCount} products',
        AppColors.success,
      ));
    }
    
    // Host images indicator for personal brand
    if ((_selectedPersonaId == 'personal_brand' || _selectedPersonaId == 'content_creator') && 
        _brandStatus?.hasHostImages == true) {
      indicators.add(_buildAssetChip(
        Icons.person,
        '${_brandStatus!.hostImageCount} photos ready',
        AppColors.success,
      ));
    }
    
    if (indicators.isEmpty) return const SizedBox.shrink();
    
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: indicators,
    );
  }
  
  Widget _buildAssetChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.small.copyWith(color: color, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
  
  /// Build Industry & Tone compact selector
  Widget _buildIndustryToneSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your Content Profile',
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            // Industry dropdown
            Expanded(
              child: _buildCompactDropdown(
                label: 'Industry',
                value: _selectedIndustryId,
                items: _options?.industries ?? [],
                onChanged: (value) => setState(() => _selectedIndustryId = value),
                itemBuilder: (industry) => '${industry.emoji} ${industry.name}',
                idGetter: (industry) => industry.id,
              ),
            ),
            const SizedBox(width: 12),
            // Tone dropdown
            Expanded(
              child: _buildCompactDropdown(
                label: 'Tone',
                value: _selectedToneId,
                items: _options?.brandTones ?? [],
                onChanged: (value) => setState(() => _selectedToneId = value),
                itemBuilder: (tone) => '${tone.emoji} ${tone.name}',
                idGetter: (tone) => tone.id,
              ),
            ),
          ],
        ),
        if (_selectedIndustryId != null || _selectedToneId != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.check, color: AppColors.success, size: 14),
              const SizedBox(width: 6),
              Text(
                'Using settings from your brand profile',
                style: AppTextStyles.small.copyWith(color: AppColors.success),
              ),
            ],
          ),
        ],
      ],
    );
  }
  
  /// Build compact dropdown selector
  Widget _buildCompactDropdown<T>({
    required String label,
    required String? value,
    required List<T> items,
    required void Function(String?) onChanged,
    required String Function(T) itemBuilder,
    required String Function(T) idGetter,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          hint: Text(label, style: AppTextStyles.small.copyWith(color: AppColors.textSecondary)),
          isExpanded: true,
          icon: const Icon(Icons.expand_more, size: 20),
          style: AppTextStyles.body.copyWith(fontSize: 13),
          items: items.map((item) {
            return DropdownMenuItem<String>(
              value: idGetter(item),
              child: Text(
                itemBuilder(item),
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body.copyWith(fontSize: 13),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
  
  /// Build logo usage option
  Widget _buildLogoUsageOption() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          // Logo preview
          if (_brandStatus?.brandInfo?.logoUrl != null)
            Container(
              width: 48,
              height: 48,
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: _brandStatus!.brandInfo!.logoUrl!,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Icon(Icons.image, color: AppColors.primary),
                  errorWidget: (context, url, error) => Icon(Icons.business, color: AppColors.primary),
                ),
              ),
            )
          else
            Container(
              width: 48,
              height: 48,
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.business, color: AppColors.primary),
            ),
          
          // Label and toggle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Use logo on images',
                  style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  'Add as watermark on AI-generated images',
                  style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          
          Switch(
            value: _useLogoAsWatermark,
            onChanged: (value) => setState(() => _useLogoAsWatermark = value),
            activeColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  /// Get persona-specific hint text for the intro field (concise)
  String _getIntroHintText(PlanPersona? persona) {
    switch (persona?.id) {
      case 'personal_brand':
        return 'E.g., CEO of APPZAP food tech company. Expert in technology & business strategy. Sharing startup insights...';
      case 'product_sales':
        return 'E.g., Online shop selling organic skincare. Natural Lao ingredients. Target: health-conscious women 25-45...';
      case 'content_creator':
        return 'E.g., Food & travel content creator. 50K followers. Sharing authentic Lao experiences...';
      case 'local_business':
        return 'E.g., Coffee shop owner in Vientiane. Specialty Lao coffee & pastries. Young professionals & tourists...';
      default:
        return 'E.g., I\'m the CEO of a tech company specializing in food delivery...';
    }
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
