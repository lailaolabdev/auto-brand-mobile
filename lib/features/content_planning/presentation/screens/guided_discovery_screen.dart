import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/models/plan_discovery_model.dart';
import '../../data/repositories/plan_discovery_repository.dart';

/// AI-Guided Content Plan Discovery Screen
/// A step-by-step wizard that asks simple questions to generate a personalized strategy
class GuidedDiscoveryScreen extends StatefulWidget {
  const GuidedDiscoveryScreen({super.key});

  @override
  State<GuidedDiscoveryScreen> createState() => _GuidedDiscoveryScreenState();
}

class _GuidedDiscoveryScreenState extends State<GuidedDiscoveryScreen>
    with TickerProviderStateMixin {
  final PlanDiscoveryRepository _repository = PlanDiscoveryRepository();
  final PageController _pageController = PageController();
  final TextEditingController _introController = TextEditingController();

  // Data
  PlanDiscoveryOptions? _options;
  bool _isLoading = true;
  String? _error;

  // User selections
  String? _selectedPersonaId;
  String? _selectedGoalId;
  String? _selectedComfortId;
  String? _selectedStyleId;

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
    _loadOptions();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _introController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final options = await _repository.getDiscoveryOptions();
      if (mounted) {
        setState(() {
          _options = options;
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

  void _nextStep() {
    if (_currentStep < _totalSteps - 1) {
      // Validate current step
      if (!_validateCurrentStep()) return;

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

    final input = PlanDiscoveryInput(
      personaId: _selectedPersonaId!,
      userIntro: _introController.text.trim(),
      successGoalId: _selectedGoalId!,
      comfortLevelId: _selectedComfortId!,
      visualStyleId: _selectedStyleId!,
    );

    // Navigate to strategy screen with input
    context.push('/content-planning/strategy', extra: {
      'input': input,
      'options': _options,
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
              _loadOptions();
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
        child: Row(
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
      ),
    );
  }

  // ========== STEP 2: INTRO ==========
  Widget _buildIntroStep() {
    final selectedPersona = _options?.personas
        .where((p) => p.id == _selectedPersonaId)
        .firstOrNull;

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
            'In one sentence, who are you and what do you do?',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Text input
          TextField(
            controller: _introController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: selectedPersona?.exampleIntro ?? 'E.g., I\'m the CEO of a tech company...',
              hintStyle: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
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
            ),
            style: AppTextStyles.body,
          ),

          const SizedBox(height: 16),

          // Helper text
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline, color: Colors.blue.shade700, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'The more specific you are, the better your content strategy will be!',
                    style: AppTextStyles.small.copyWith(color: Colors.blue.shade700),
                  ),
                ),
              ],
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
        child: Row(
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
