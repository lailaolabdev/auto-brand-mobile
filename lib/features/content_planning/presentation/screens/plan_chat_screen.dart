import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/repositories/pricing_repository.dart';
import '../../data/models/pricing_model.dart';

/// Chat-based content plan creation screen
/// Conversational UI for gathering plan requirements
class PlanChatScreen extends StatefulWidget {
  const PlanChatScreen({super.key});

  @override
  State<PlanChatScreen> createState() => _PlanChatScreenState();
}

class _PlanChatScreenState extends State<PlanChatScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  // Chat messages
  final List<_ChatMessage> _messages = [];
  
  // Collected data
  final List<String> _selectedGoals = [];
  String _userDescription = '';
  final List<File> _referenceImages = [];
  String _selectedDuration = '7_days';
  final String _selectedFrequency = 'light';
  
  // Current step
  int _currentStep = 0;
  bool _isTyping = false;
  bool _showGoalChips = false;
  bool _showDurationChips = false;
  bool _canProceed = false;

  // Pricing data
  ContentPlanPricingResponse? _pricingData;

  // Goal options
  final List<_GoalOption> _goalOptions = [
    _GoalOption('drive_sales', '💰', 'Drive More Sales'),
    _GoalOption('increase_awareness', '📢', 'Increase Brand Awareness'),
    _GoalOption('engagement', '💬', 'Boost Engagement'),
    _GoalOption('launch_product', '🚀', 'Launch New Product'),
    _GoalOption('educate', '📚', 'Educate Audience'),
    _GoalOption('build_authority', '🎯', 'Build Authority'),
  ];

  @override
  void initState() {
    super.initState();
    _loadPricing();
    _startConversation();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadPricing() async {
    try {
      final repository = PricingRepository();
      _pricingData = await repository.getContentPlanPricing(currency: 'LAK');
      if (mounted) setState(() {});
    } catch (e) {
      print('Error loading pricing: $e');
    }
  }

  void _startConversation() {
    // Add welcome message after a short delay
    Future.delayed(const Duration(milliseconds: 500), () {
      _addBotMessage(
        "👋 Hi! I'm your AI marketing assistant.\n\n"
        "I'll help you create an amazing content plan for your brand. "
        "Let's get started!",
      );
      
      Future.delayed(const Duration(milliseconds: 800), () {
        _addBotMessage(
          "🎯 What would you like to achieve with this content plan?\n\n"
          "Tap one or more goals below, or tell me in your own words.",
        );
        setState(() {
          _showGoalChips = true;
          _currentStep = 1;
        });
      });
    });
  }

  void _addBotMessage(String text) {
    setState(() {
      _isTyping = true;
    });
    
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _isTyping = false;
          _messages.add(_ChatMessage(
            text: text,
            isUser: false,
            timestamp: DateTime.now(),
          ));
        });
        _scrollToBottom();
      }
    });
  }

  void _addUserMessage(String text, {List<File>? images}) {
    setState(() {
      _messages.add(_ChatMessage(
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
        images: images,
      ));
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onGoalSelected(String goalId) {
    setState(() {
      if (_selectedGoals.contains(goalId)) {
        _selectedGoals.remove(goalId);
      } else {
        _selectedGoals.add(goalId);
      }
    });
  }

  void _confirmGoals() {
    if (_selectedGoals.isEmpty) {
      AppSnackBar.showError(context, 'Please select at least one goal');
      return;
    }

    // Add user message with selected goals
    final goalNames = _selectedGoals.map((id) {
      return _goalOptions.firstWhere((g) => g.id == id).label;
    }).join(', ');
    
    _addUserMessage(goalNames);
    setState(() => _showGoalChips = false);

    // Bot response
    Future.delayed(const Duration(milliseconds: 500), () {
      _addBotMessage(
        "Great choices! 🎉\n\n"
        "Now, tell me more about what you'd like to achieve. "
        "For example:\n\n"
        "• What products are you promoting?\n"
        "• Any specific campaign or launch?\n"
        "• Who's your target audience?\n"
        "• Any style preferences?\n\n"
        "You can also add inspiration images! 📷",
      );
      setState(() => _currentStep = 2);
    });
  }

  void _submitDescription() {
    final text = _textController.text.trim();
    if (text.isEmpty && _referenceImages.isEmpty) {
      AppSnackBar.showError(context, 'Please describe your content plan or add images');
      return;
    }

    _userDescription = text;
    _addUserMessage(text.isNotEmpty ? text : 'Added ${_referenceImages.length} reference images', 
      images: _referenceImages.isNotEmpty ? List.from(_referenceImages) : null);
    _textController.clear();

    // Bot response
    Future.delayed(const Duration(milliseconds: 500), () {
      String response = "Perfect! ";
      if (_referenceImages.isNotEmpty) {
        response += "I love the reference images you shared! 😍\n\n";
      }
      response += "Last question: How long should this content plan run?";
      
      _addBotMessage(response);
      setState(() {
        _showDurationChips = true;
        _currentStep = 3;
      });
    });
  }

  void _selectDuration(String durationId) {
    setState(() {
      _selectedDuration = durationId;
    });

    // Get duration label
    String durationLabel = '7 Days';
    if (_pricingData != null) {
      final duration = _pricingData!.getDuration(durationId);
      if (duration != null) {
        durationLabel = duration.label;
      }
    }

    _addUserMessage(durationLabel);
    setState(() => _showDurationChips = false);

    // Bot final response
    Future.delayed(const Duration(milliseconds: 500), () {
      _addBotMessage(
        "Awesome! 🎊\n\n"
        "I have everything I need to create your personalized content plan. "
        "Let me show you a summary before we generate your content!",
      );
      setState(() {
        _currentStep = 4;
        _canProceed = true;
      });
    });
  }

  Future<void> _pickImages() async {
    try {
      final images = await _imagePicker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      
      if (images.isNotEmpty && mounted) {
        setState(() {
          _referenceImages.addAll(images.map((xfile) => File(xfile.path)));
        });
        if (mounted) AppSnackBar.showSuccess(context, 'Added ${images.length} image(s)');
      }
    } catch (e) {
      if (mounted) AppSnackBar.showError(context, 'Failed to pick images');
    }
  }

  void _removeImage(int index) {
    setState(() {
      _referenceImages.removeAt(index);
    });
  }

  void _proceedToReview() {
    // Calculate pricing
    PricingEntry? pricing;
    if (_pricingData != null) {
      pricing = _pricingData!.getPrice(_selectedDuration, _selectedFrequency);
    }

    // Navigate directly to premium payment screen
    context.push('/content-planning/premium-payment', extra: {
      'selectedProductIds': <String>[],
      'goals': _selectedGoals,
      'themes': ['product_highlights', 'brand_story'], // AI will determine themes
      'duration': _selectedDuration,
      'frequency': _selectedFrequency,
      'description': _userDescription,
      'referenceImages': _referenceImages.map((f) => f.path).toList(),
      'postingTimes': ['19:00'],
      'totalPosts': pricing?.totalPosts ?? 7,
      'totalPrice': pricing?.price ?? 0.0,
      'isFree': pricing?.isFree ?? false,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI Planner', style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  _isTyping ? 'typing...' : 'Online',
                  style: AppTextStyles.small.copyWith(
                    color: _isTyping ? AppColors.primary : AppColors.success,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Chat messages
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_isTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isTyping) {
                  return _buildTypingIndicator();
                }
                return _buildMessageBubble(_messages[index]);
              },
            ),
          ),

          // Goal chips
          if (_showGoalChips) _buildGoalChips(),

          // Duration chips
          if (_showDurationChips) _buildDurationChips(),

          // Reference images preview
          if (_referenceImages.isNotEmpty && _currentStep == 2) _buildImagePreview(),

          // Input or proceed button
          if (_canProceed)
            _buildProceedButton()
          else if (_currentStep == 2)
            _buildTextInput()
          else
            const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(0),
                const SizedBox(width: 4),
                _buildDot(1),
                const SizedBox(width: 4),
                _buildDot(2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 600 + (index * 200)),
      builder: (context, value, child) {
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.3 + (value * 0.5)),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }

  Widget _buildMessageBubble(_ChatMessage message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!message.isUser) ...[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.auto_awesome, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: message.isUser ? AppColors.primary : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(18).copyWith(
                  bottomLeft: message.isUser ? null : const Radius.circular(4),
                  bottomRight: message.isUser ? const Radius.circular(4) : null,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: AppTextStyles.body.copyWith(
                      color: message.isUser ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  if (message.images != null && message.images!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: message.images!.map((file) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            file,
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('h:mm a').format(message.timestamp),
                    style: AppTextStyles.small.copyWith(
                      color: message.isUser 
                          ? Colors.white.withValues(alpha: 0.7)
                          : AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (message.isUser) const SizedBox(width: 40),
        ],
      ),
    );
  }

  Widget _buildGoalChips() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _goalOptions.map((goal) {
              final isSelected = _selectedGoals.contains(goal.id);
              return GestureDetector(
                onTap: () => _onGoalSelected(goal.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(goal.emoji, style: const TextStyle(fontSize: 16)),
                      const SizedBox(width: 6),
                      Text(
                        goal.label,
                        style: AppTextStyles.body.copyWith(
                          color: isSelected ? Colors.white : AppColors.textPrimary,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.check, color: Colors.white, size: 16),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _selectedGoals.isEmpty ? null : _confirmGoals,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              _selectedGoals.isEmpty 
                  ? 'Select at least one goal' 
                  : 'Continue with ${_selectedGoals.length} goal${_selectedGoals.length > 1 ? 's' : ''}',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDurationChips() {
    final durations = _pricingData?.durations ?? [];
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: durations.map((duration) {
          final pricing = _pricingData?.getPrice(duration.id, _selectedFrequency);
          final isFree = pricing?.isFree ?? false;
          
          return GestureDetector(
            onTap: () => _selectDuration(duration.id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isFree ? AppColors.success : Colors.grey.shade300,
                  width: isFree ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  if (isFree)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'FREE TRIAL',
                        style: AppTextStyles.small.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  Text(
                    duration.label,
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${pricing?.totalPosts ?? duration.days} posts',
                    style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isFree ? 'FREE' : '${NumberFormat('#,###').format(pricing?.price ?? 0)} ₭',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: isFree ? AppColors.success : AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildImagePreview() {
    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _referenceImages.length,
        itemBuilder: (context, index) {
          return Stack(
            children: [
              Container(
                margin: const EdgeInsets.only(right: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    _referenceImages[index],
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 12,
                child: GestureDetector(
                  onTap: () => _removeImage(index),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, color: Colors.white, size: 14),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTextInput() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _pickImages,
            icon: Icon(Icons.add_photo_alternate_outlined, color: AppColors.primary),
          ),
          Expanded(
            child: TextField(
              controller: _textController,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(
                hintText: 'Tell me about your content plan...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _submitDescription,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProceedButton() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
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
          onPressed: _proceedToReview,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.auto_awesome, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                'Review My Plan',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward, color: Colors.white, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

// Helper classes
class _ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<File>? images;

  _ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.images,
  });
}

class _GoalOption {
  final String id;
  final String emoji;
  final String label;

  _GoalOption(this.id, this.emoji, this.label);
}
