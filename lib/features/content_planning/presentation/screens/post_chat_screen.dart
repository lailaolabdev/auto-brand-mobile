import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/services/global_websocket_service.dart';
import '../../../../core/network/dio_client.dart';
import 'package:dio/dio.dart';
import '../../../../shared/models/post_model.dart';
import '../../../../shared/widgets/fullscreen_image_viewer.dart';
import '../../data/repositories/post_review_repository.dart';

/// Chat-based content regeneration screen
/// Allows users to chat with AI to refine their post content
class PostChatScreen extends StatefulWidget {
  final String postId;
  final Post? initialPost;

  const PostChatScreen({
    super.key,
    required this.postId,
    this.initialPost,
  });

  @override
  State<PostChatScreen> createState() => _PostChatScreenState();
}

class _PostChatScreenState extends State<PostChatScreen> {
  final PostReviewRepository _repository = PostReviewRepository();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  
  // WebSocket for real-time job updates
  final GlobalWebSocketService _webSocketService = GlobalWebSocketService();
  StreamSubscription<WebSocketEvent>? _wsSubscription;

  Post? _post;
  List<ChatConversation> _conversations = [];
  List<QuickActionItem> _quickActions = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _error;
  
  // Job tracking for real-time updates
  String? _currentJobId;
  String _processingStatus = '';
  bool _isProcessingText = false;
  bool _isProcessingImage = false;
  
  // Track selected quick actions
  final Set<String> _selectedQuickActionIds = {};
  
  // Reference images for AI guidance
  final List<File> _referenceImages = [];
  final List<String> _uploadedImageUrls = [];
  bool _isUploadingImages = false;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _loadChatHistory();
    _connectWebSocket();
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }
  
  /// Connect to WebSocket and listen for job progress updates
  void _connectWebSocket() {
    print('🔌 [POST_CHAT] Setting up WebSocket subscription...');
    
    // Ensure WebSocket is connected
    if (!_webSocketService.isConnected) {
      print('🔌 [POST_CHAT] WebSocket not connected, connecting now...');
      _webSocketService.connect();
    } else {
      print('🔌 [POST_CHAT] WebSocket already connected');
    }
    
    // Listen for ALL events first (for debugging)
    _wsSubscription = _webSocketService.events.listen((event) {
      print('🔔 [POST_CHAT] RAW WebSocket event received:');
      print('   - type: ${event.type}');
      print('   - isJobEvent: ${event.isJobEvent}');
      print('   - jobId from event: ${event.jobId}');
      print('   - currentJobId tracking: $_currentJobId');
      print('   - data keys: ${event.data.keys.toList()}');
      
      _handleWebSocketEvent(event);
    });
    
    print('🔌 [POST_CHAT] ✅ WebSocket subscription active');
  }
  
  /// Handle WebSocket events for job progress
  void _handleWebSocketEvent(WebSocketEvent event) {
    // Early exit checks with logging
    if (!mounted) {
      print('⚠️ [POST_CHAT] Widget not mounted, ignoring event');
      return;
    }
    
    if (_currentJobId == null) {
      print('⚠️ [POST_CHAT] No current job ID, ignoring event (type: ${event.type})');
      return;
    }
    
    // Check if this is a job event
    if (!event.isJobEvent) {
      print('ℹ️ [POST_CHAT] Not a job event (type: ${event.type}), skipping');
      return;
    }
    
    // Check if this event is for our current job
    final eventJobId = event.jobId;
    print('🔍 [POST_CHAT] Comparing job IDs:');
    print('   - Event job ID: $eventJobId');
    print('   - Current job ID: $_currentJobId');
    
    if (eventJobId != _currentJobId) {
      print('⚠️ [POST_CHAT] Job ID mismatch, ignoring event');
      return;
    }
    
    print('✅ [POST_CHAT] Processing event: ${event.type} for job $eventJobId');
    print('   - progress: ${event.progress}');
    print('   - currentStep: ${event.currentStep}');
    
    if (event.isJobProgress) {
      _handleJobProgress(event);
    } else if (event.isJobCompleted) {
      _handleJobCompleted(event);
    } else if (event.isJobFailed) {
      _handleJobFailed(event);
    }
  }
  
  /// Handle job progress updates
  void _handleJobProgress(WebSocketEvent event) {
    final step = event.currentStep ?? '';
    final progress = event.progress ?? 0;
    
    setState(() {
      _processingStatus = step;
      _isProcessingText = step.toLowerCase().contains('text') || 
                          step.toLowerCase().contains('caption') ||
                          step.contains('ຂໍ້ຄວາມ');
      _isProcessingImage = step.toLowerCase().contains('image') || 
                           step.toLowerCase().contains('ຮູບ') ||
                           step.toLowerCase().contains('drawing');
    });
    
    print('📡 [POST_CHAT] Progress: $progress% - $step');
  }
  
  /// Handle job completion - refresh chat history
  void _handleJobCompleted(WebSocketEvent event) {
    print('📡 [POST_CHAT] Job completed! Refreshing chat...');
    
    setState(() {
      _currentJobId = null;
      _processingStatus = '';
      _isSending = false; // Reset sending state
      _isProcessingText = false;
      _isProcessingImage = false;
    });
    
    // Fetch the updated chat history to get the AI response
    _loadChatHistory().then((_) {
      _scrollToBottom();
      
      // Show success feedback
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('✅ Content updated successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    });
  }
  
  /// Handle job failure
  void _handleJobFailed(WebSocketEvent event) {
    final errorMsg = event.errorMessage ?? 'Generation failed';
    print('📡 [POST_CHAT] Job failed: $errorMsg');
    
    setState(() {
      _currentJobId = null;
      _processingStatus = '';
      _isSending = false;
      _isProcessingText = false;
      _isProcessingImage = false;
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: AppColors.error,
          action: event.canRetry 
              ? SnackBarAction(label: 'Retry', onPressed: () {})
              : null,
        ),
      );
    }
  }

  Future<void> _loadChatHistory() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final response = await _repository.getChatHistory(widget.postId);
      
      setState(() {
        _post = response.post;
        _conversations = response.conversations;
        _quickActions = response.quickActions;
        _isLoading = false;
      });

      _scrollToBottom();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  /// Build the combined message from selected quick actions and manual input
  String _buildCombinedMessage() {
    final List<String> parts = [];
    
    // Add selected quick action prompts
    for (final action in _quickActions) {
      if (_selectedQuickActionIds.contains(action.id)) {
        parts.add(action.promptHint);
      }
    }
    
    // Add manual text if any
    final manualText = _messageController.text.trim();
    if (manualText.isNotEmpty) {
      parts.add(manualText);
    }
    
    return parts.join(', ');
  }

  /// Clear all selections after sending
  void _clearSelections() {
    setState(() {
      _selectedQuickActionIds.clear();
      _referenceImages.clear();
      _uploadedImageUrls.clear();
    });
    _messageController.clear();
  }
  
  /// Pick reference images from gallery
  Future<void> _pickReferenceImages() async {
    try {
      final List<XFile> images = await _imagePicker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      
      if (images.isNotEmpty && mounted) {
        setState(() {
          // Limit to 3 reference images
          for (final image in images.take(3 - _referenceImages.length)) {
            _referenceImages.add(File(image.path));
          }
        });
      }
    } catch (e) {
      print('❌ [POST_CHAT] Error picking images: $e');
    }
  }
  
  /// Remove a reference image
  void _removeReferenceImage(int index) {
    setState(() {
      _referenceImages.removeAt(index);
      if (index < _uploadedImageUrls.length) {
        _uploadedImageUrls.removeAt(index);
      }
    });
  }
  
  /// Upload reference images to S3
  Future<List<String>> _uploadReferenceImages() async {
    print('📤 [POST_CHAT] Starting image upload...');
    print('📤 [POST_CHAT] Images to upload: ${_referenceImages.length}');
    
    if (_referenceImages.isEmpty) {
      print('📤 [POST_CHAT] No images to upload');
      return [];
    }
    
    setState(() => _isUploadingImages = true);
    
    final List<String> urls = [];
    try {
      final dio = DioClient().dio;
      
      for (int i = 0; i < _referenceImages.length; i++) {
        final file = _referenceImages[i];
        print('📤 [POST_CHAT] Uploading image ${i + 1}/${_referenceImages.length}...');
        print('   - Path: ${file.path}');
        
        final formData = FormData.fromMap({
          'image': await MultipartFile.fromFile(
            file.path,
            filename: 'ref_${DateTime.now().millisecondsSinceEpoch}_$i.jpg',
          ),
        });
        
        // Upload to a temporary endpoint
        final response = await dio.post(
          '/brands/current/host-images/temp-upload',
          data: formData,
        );
        
        print('📤 [POST_CHAT] Upload response status: ${response.statusCode}');
        print('📤 [POST_CHAT] Upload response data: ${response.data}');
        
        if (response.data != null && response.data['url'] != null) {
          final url = response.data['url'] as String;
          urls.add(url);
          print('✅ [POST_CHAT] Image ${i + 1} uploaded: $url');
        } else {
          print('⚠️ [POST_CHAT] Image ${i + 1} upload response missing URL!');
          print('   - Response data: ${response.data}');
        }
      }
    } catch (e, stackTrace) {
      print('❌ [POST_CHAT] Error uploading images: $e');
      print('❌ [POST_CHAT] Stack trace: $stackTrace');
    } finally {
      if (mounted) {
        setState(() => _isUploadingImages = false);
      }
    }
    
    print('📤 [POST_CHAT] Upload complete. URLs obtained: ${urls.length}');
    for (int i = 0; i < urls.length; i++) {
      print('   - URL ${i + 1}: ${urls[i]}');
    }
    
    return urls;
  }

  /// Toggle quick action selection
  void _toggleQuickAction(QuickActionItem action) {
    setState(() {
      if (_selectedQuickActionIds.contains(action.id)) {
        _selectedQuickActionIds.remove(action.id);
      } else {
        _selectedQuickActionIds.add(action.id);
      }
    });
  }

  /// Check if there's anything to send
  bool get _canSend {
    return _selectedQuickActionIds.isNotEmpty || 
           _messageController.text.trim().isNotEmpty;
  }

  Future<void> _sendMessage(String message) async {
    if (message.trim().isEmpty || _isSending) return;

    final userMessage = message.trim();
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('📤 [POST_CHAT] SEND MESSAGE FLOW STARTED (Optimistic UI)');
    print('═══════════════════════════════════════════════════════════');
    print('📤 [POST_CHAT] User message: $userMessage');
    print('📤 [POST_CHAT] Reference images count: ${_referenceImages.length}');
    
    // ═══════════════════════════════════════════════════════════════════
    // STEP 1: CAPTURE LOCAL IMAGES BEFORE CLEARING (for instant preview)
    // ═══════════════════════════════════════════════════════════════════
    final localImagePaths = _referenceImages.map((f) => f.path).toList();
    final hasImages = localImagePaths.isNotEmpty;
    print('📤 [POST_CHAT] Local image paths: $localImagePaths');
    
    // Clear UI selections immediately
    _clearSelections();

    // ═══════════════════════════════════════════════════════════════════
    // STEP 2: SHOW MESSAGE IMMEDIATELY WITH LOCAL IMAGES (WhatsApp-style)
    // ═══════════════════════════════════════════════════════════════════
    final tempMsgId = 'temp_user_${DateTime.now().millisecondsSinceEpoch}';
    final tempUserConv = ChatConversation(
      id: tempMsgId,
      postId: widget.postId,
      role: 'user',
      message: userMessage,
      createdAt: DateTime.now(),
      localImagePaths: hasImages ? localImagePaths : null,
      uploadStatus: hasImages ? MessageUploadStatus.uploading : MessageUploadStatus.sending,
    );
    
    print('📤 [POST_CHAT] Created temp user message with:');
    print('   - message: $userMessage');
    print('   - localImagePaths: ${tempUserConv.localImagePaths}');
    print('   - uploadStatus: ${tempUserConv.uploadStatus}');

    setState(() {
      _conversations.add(tempUserConv);
      _isSending = true;
      _processingStatus = hasImages ? 'Uploading images...' : 'Sending...';
      _isProcessingText = true;
    });

    _scrollToBottom();

    // ═══════════════════════════════════════════════════════════════════
    // STEP 3: UPLOAD IMAGES IN BACKGROUND (if any)
    // ═══════════════════════════════════════════════════════════════════
    List<String> imageUrls = [];
    if (hasImages) {
      print('📤 [POST_CHAT] Uploading ${localImagePaths.length} reference images in background...');
      
      // Create File objects from local paths for upload
      final imagesToUpload = localImagePaths.map((p) => File(p)).toList();
      
      // Temporarily add to _referenceImages for upload function
      _referenceImages.addAll(imagesToUpload);
      
      imageUrls = await _uploadReferenceImages();
      print('📤 [POST_CHAT] Upload complete. Got ${imageUrls.length} URLs');
      
      // IMPORTANT: Clear _referenceImages after upload to remove from input area
      if (mounted) {
        setState(() {
          _referenceImages.clear();
          _uploadedImageUrls.clear();
        });
      }
      
      // Update message status based on upload result
      if (mounted) {
        final msgIndex = _conversations.indexWhere((c) => c.id == tempMsgId);
        if (msgIndex >= 0) {
          if (imageUrls.isEmpty) {
            // Upload failed
            print('❌ [POST_CHAT] Image upload failed, marking message as failed');
            setState(() {
              _conversations[msgIndex] = _conversations[msgIndex].copyWith(
                uploadStatus: MessageUploadStatus.failed,
                uploadError: 'Failed to upload images. Tap to retry.',
              );
            });
          } else {
            // Upload succeeded - update with remote URLs
            print('✅ [POST_CHAT] Image upload succeeded, updating message with URLs');
            setState(() {
              _conversations[msgIndex] = _conversations[msgIndex].copyWith(
                referenceImages: imageUrls,
                uploadStatus: MessageUploadStatus.sending,
              );
              _processingStatus = 'Sending...';
            });
          }
        }
      }
      
      // If upload failed, stop here and let user retry
      if (imageUrls.isEmpty && hasImages) {
        print('⚠️ [POST_CHAT] Stopping due to upload failure');
        setState(() {
          _isSending = false;
          _processingStatus = '';
        });
        return;
      }
    }

    // ═══════════════════════════════════════════════════════════════════
    // STEP 4: SEND MESSAGE TO SERVER
    // ═══════════════════════════════════════════════════════════════════
    try {
      print('');
      print('📤 [POST_CHAT] Calling async regeneration endpoint...');
      print('📤 [POST_CHAT] Reference image URLs being sent: $imageUrls');
      
      // Use async endpoint for real-time progress updates via WebSocket
      final asyncResponse = await _repository.sendChatMessageAsync(
        widget.postId,
        userMessage,
        referenceImages: imageUrls.isNotEmpty ? imageUrls : null,
      );
      
      print('');
      print('📥 [POST_CHAT] ✅ ASYNC RESPONSE RECEIVED');
      print('📥 [POST_CHAT] Job ID: ${asyncResponse.jobId}');
      print('📥 [POST_CHAT] Text change: ${asyncResponse.changesPlanned.textChange}');
      print('📥 [POST_CHAT] Image change: ${asyncResponse.changesPlanned.imageChange}');
      
      if (!mounted) {
        print('⚠️ [POST_CHAT] Widget no longer mounted, aborting');
        return;
      }
      
      // Update temp message status to "sent"
      final msgIndex = _conversations.indexWhere((c) => c.id == tempMsgId);
      if (msgIndex >= 0) {
        setState(() {
          _conversations[msgIndex] = _conversations[msgIndex].copyWith(
            uploadStatus: MessageUploadStatus.sent,
          );
        });
      }
      
      // Store job ID for WebSocket tracking
      print('📥 [POST_CHAT] Setting _currentJobId to: ${asyncResponse.jobId}');
      setState(() {
        _currentJobId = asyncResponse.jobId;
        _isProcessingText = asyncResponse.changesPlanned.textChange;
        _isProcessingImage = asyncResponse.changesPlanned.imageChange;
        _processingStatus = asyncResponse.changesPlanned.textChange 
            ? 'Generating text...' 
            : 'Generating image...';
      });
      print('📥 [POST_CHAT] _currentJobId is now: $_currentJobId');
      print('📥 [POST_CHAT] Now waiting for WebSocket events...');
      print('═══════════════════════════════════════════════════════════');
      print('');
      
      // Replace temp message with real user message if provided (has server-side ID)
      if (asyncResponse.userMessage != null) {
        setState(() {
          final msgIdx = _conversations.indexWhere((c) => c.id == tempMsgId);
          if (msgIdx >= 0) {
            // Keep local images for display, merge with server data
            _conversations[msgIdx] = asyncResponse.userMessage!.copyWith(
              localImagePaths: localImagePaths.isNotEmpty ? localImagePaths : null,
              uploadStatus: MessageUploadStatus.sent,
            );
          }
        });
      }
      
      _scrollToBottom();
      
    } on JobAlreadyRunningException catch (e) {
      print('⚠️ [POST_CHAT] Job already running: ${e.jobId}');
      setState(() {
        _conversations.removeLast();
        _isSending = false;
        _processingStatus = '';
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('A regeneration is already in progress. Please wait.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e, stackTrace) {
      print('⚠️ [POST_CHAT] Async failed: $e');
      print('⚠️ [POST_CHAT] Stack: $stackTrace');
      print('⚠️ [POST_CHAT] Falling back to sync endpoint...');
      
      // Fallback to synchronous endpoint
      await _sendMessageSync(userMessage);
    }
  }
  
  /// Synchronous message sending - reliable real-time response
  Future<void> _sendMessageSync(String userMessage) async {
    try {
      print('📤 [POST_CHAT] Falling back to sync endpoint...');
      final response = await _repository.sendChatMessage(
        widget.postId,
        userMessage,
      );
      print('📥 [POST_CHAT] Sync response received');

      if (!mounted) return;

      setState(() {
        // Remove temp message and add real ones
        _conversations.removeLast();
        _conversations.add(response.userMessage);
        _conversations.add(response.aiResponse);
        _post = response.post;
        _isSending = false;
        _processingStatus = '';
        _currentJobId = null;
      });

      await Future.delayed(const Duration(milliseconds: 100));
      _scrollToBottom();
      
      if (mounted && (response.textChanged || response.imageChanged)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    response.textChanged && response.imageChanged
                        ? '✅ ອັບເດດຂໍ້ຄວາມ ແລະ ຮູບພາບແລ້ວ!'
                        : response.textChanged
                            ? '✅ ອັບເດດຂໍ້ຄວາມແລ້ວ!'
                            : '✅ ອັບເດດຮູບພາບແລ້ວ!',
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ [POST_CHAT] Sync error: $e');
      if (!mounted) return;
      
      setState(() {
        _conversations.removeLast();
        _isSending = false;
        _processingStatus = '';
        _currentJobId = null;
      });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handleApprove() async {
    if (_post == null) return;

    try {
      await _repository.approvePost(widget.postId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ ອະນຸມັດໂພສສຳເລັດແລ້ວ!'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('AI Content Assistant'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (_post != null && _post!.approvalStatus != 'approved')
            TextButton.icon(
              onPressed: _handleApprove,
              icon: const Icon(Icons.check, size: 20),
              label: const Text('ອະນຸມັດ'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.green,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Content preview (collapsible)
          if (_post != null) _buildContentPreview(),

          // Chat messages
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _buildErrorState()
                    : _buildChatMessages(),
          ),

          // Quick actions
          if (_quickActions.isNotEmpty && !_isSending)
            _buildQuickActions(),

          // Message input
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildContentPreview() {
    return GestureDetector(
      onTap: () => _showFullPostDetail(),
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image thumbnail - tappable for zoom
            if (_post!.imageUrl != null)
              GestureDetector(
                onTap: () => _openImageViewer(_post!.imageUrl!, _post!.caption),
                child: Hero(
                  tag: 'post_image_${_post!.id}',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: _post!.imageUrl!,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        width: 80,
                        height: 80,
                        color: AppColors.divider,
                        child: const Icon(Icons.image, color: AppColors.textSecondary),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        width: 80,
                        height: 80,
                        color: AppColors.divider,
                        child: const Icon(Icons.broken_image, color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
              ),
            
            if (_post!.imageUrl != null) const SizedBox(width: 12),

            // Caption preview
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'ຂໍ້ຄວາມປັດຈຸບັນ:',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.open_in_full,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _post!.caption,
                    style: AppTextStyles.body,
                    maxLines: 6, // Show 4-5 lines + hashtags
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Open image in fullscreen viewer with zoom
  void _openImageViewer(String imageUrl, [String? caption]) {
    FullscreenImageViewer.show(
      context,
      imageUrl: imageUrl,
      heroTag: 'post_image_${_post?.id ?? 'generated'}',
      caption: caption,
    );
  }

  /// Show full post detail in a bottom sheet
  void _showFullPostDetail() {
    if (_post == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildFullDetailSheet(),
    );
  }

  Widget _buildFullDetailSheet() {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Text(
                      'ລາຍລະອຽດໂພສ',
                      style: AppTextStyles.h3,
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Full image with tap to zoom
                      if (_post!.imageUrl != null) ...[
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop(); // Close bottom sheet
                            _openImageViewer(_post!.imageUrl!, _post!.caption);
                          },
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CachedNetworkImage(
                                  imageUrl: _post!.imageUrl!,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    height: 250,
                                    color: AppColors.divider,
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                                  errorWidget: (_, __, ___) => Container(
                                    height: 250,
                                    color: AppColors.divider,
                                    child: const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                        SizedBox(height: 8),
                                        Text('ບໍ່ສາມາດໂຫຼດຮູບໄດ້'),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Zoom icon overlay
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.zoom_in, color: Colors.white, size: 18),
                                      SizedBox(width: 4),
                                      Text(
                                        'ແຕະເພື່ອຂະຫຍາຍ',
                                        style: TextStyle(color: Colors.white, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Full caption
                      Text(
                        'ຂໍ້ຄວາມ:',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: SelectableText(
                          _post!.caption,
                          style: AppTextStyles.body,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Copy button
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            // Copy caption to clipboard
                            _copyToClipboard(_post!.caption);
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text('ຄັດລອກຂໍ້ຄວາມ'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ ຄັດລອກແລ້ວ'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  /// Show full detail of generated content from AI response
  void _showGeneratedContentDetail(ChatConversation conversation) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                // Handle bar
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Header
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Text(
                        'ເນື້ອຫາທີ່ສ້າງໃໝ່',
                        style: AppTextStyles.h3,
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                // Content
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Full image with tap to zoom
                        if (conversation.generatedImageUrl != null) ...[
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).pop(); // Close bottom sheet
                              _openImageViewer(
                                conversation.generatedImageUrl!,
                                conversation.generatedCaption,
                              );
                            },
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: CachedNetworkImage(
                                    imageUrl: conversation.generatedImageUrl!,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(
                                      height: 250,
                                      color: AppColors.divider,
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (_, __, ___) => Container(
                                      height: 250,
                                      color: AppColors.divider,
                                      child: const Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                          SizedBox(height: 8),
                                          Text('ບໍ່ສາມາດໂຫຼດຮູບໄດ້'),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // Zoom icon overlay
                                Positioned(
                                  right: 8,
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.zoom_in, color: Colors.white, size: 18),
                                        SizedBox(width: 4),
                                        Text(
                                          'ແຕະເພື່ອຂະຫຍາຍ',
                                          style: TextStyle(color: Colors.white, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        // Full caption
                        if (conversation.generatedCaption != null) ...[
                          Text(
                            'ຂໍ້ຄວາມໃໝ່:',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.divider),
                            ),
                            child: SelectableText(
                              conversation.generatedCaption!,
                              style: AppTextStyles.body,
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Copy button
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _copyToClipboard(conversation.generatedCaption!);
                              },
                              icon: const Icon(Icons.copy),
                              label: const Text('ຄັດລອກຂໍ້ຄວາມ'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: AppColors.error),
          const SizedBox(height: 16),
          Text(_error!, style: AppTextStyles.body),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadChatHistory,
            child: const Text('ລອງໃໝ່'),
          ),
        ],
      ),
    );
  }

  Widget _buildChatMessages() {
    if (_conversations.isEmpty) {
      return _buildWelcomeMessage();
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _conversations.length + (_isSending ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _conversations.length && _isSending) {
          return _buildTypingIndicator();
        }
        return _buildMessageBubble(_conversations[index]);
      },
    );
  }

  Widget _buildWelcomeMessage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.smart_toy_outlined,
              size: 32,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'AI Content Assistant',
            style: AppTextStyles.h3.copyWith(fontSize: 18),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'ບອກຂ້ອຍວ່າທ່ານຕ້ອງການປ່ຽນແປງຫຍັງ',
            style: AppTextStyles.small.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatConversation conversation) {
    final isUser = conversation.isUser;
    final hasAnyImages = conversation.hasAnyImages;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AI avatar
          if (!isUser) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary.withOpacity(0.1),
              child: Icon(
                Icons.smart_toy,
                size: 18,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
          ],

          // Message bubble with retry tap for failed messages
          Flexible(
            child: GestureDetector(
              onTap: conversation.isFailed ? () => _retryMessage(conversation) : null,
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                ),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isUser 
                      ? (conversation.isFailed ? AppColors.error : AppColors.primary) 
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(16).copyWith(
                    bottomRight: isUser ? const Radius.circular(4) : null,
                    bottomLeft: !isUser ? const Radius.circular(4) : null,
                  ),
                  border: isUser ? null : Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Show images for user messages (local OR remote)
                    if (isUser && hasAnyImages) ...[
                      _buildReferenceImagesPreview(conversation),
                      const SizedBox(height: 8),
                    ],
                    
                    // Message text
                    Text(
                      conversation.message,
                      style: AppTextStyles.body.copyWith(
                        color: isUser ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    
                    // Upload status indicator for user messages
                    if (isUser && (conversation.isUploading || conversation.isSending || conversation.isFailed)) ...[
                      const SizedBox(height: 6),
                      _buildUploadStatusIndicator(conversation),
                    ],

                    // Show generated content preview for AI responses - tappable
                    if (conversation.hasGeneratedContent) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => _showGeneratedContentDetail(conversation),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (conversation.generatedImageUrl != null) ...[
                                GestureDetector(
                                  onTap: () => _openImageViewer(
                                    conversation.generatedImageUrl!,
                                    conversation.generatedCaption,
                                  ),
                                  child: Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: CachedNetworkImage(
                                          imageUrl: conversation.generatedImageUrl!,
                                          height: 120,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      Positioned(
                                        right: 4,
                                        bottom: 4,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: Colors.black54,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: const Icon(
                                            Icons.zoom_in,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              if (conversation.generatedCaption != null) ...[
                                Text(
                                  conversation.generatedCaption!,
                                  style: AppTextStyles.small,
                                  maxLines: 8,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      'ແຕະເບິ່ງລາຍລະອຽດ',
                                      style: AppTextStyles.small.copyWith(
                                        color: AppColors.primary,
                                        fontSize: 10,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.open_in_full,
                                      size: 12,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Processing time for AI responses
                    if (!isUser && conversation.processingTimeMs != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '⚡ ${(conversation.processingTimeMs! / 1000).toStringAsFixed(1)}s',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // User avatar
          if (isUser) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: const Icon(
                Icons.person,
                size: 18,
                color: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  /// Build reference images preview (supports both local files and remote URLs)
  Widget _buildReferenceImagesPreview(ChatConversation conversation) {
    // Prefer local images for instant preview, fall back to remote URLs
    final images = conversation.hasLocalImages 
        ? conversation.localImagePaths! 
        : conversation.referenceImages!;
    final isLocal = conversation.hasLocalImages;
    
    return SizedBox(
      height: 60,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: images.length,
        itemBuilder: (context, index) {
          return Padding(
            padding: EdgeInsets.only(
              right: index < images.length - 1 ? 6 : 0,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(
                children: [
                  // Image (local file or network)
                  if (isLocal)
                    Image.file(
                      File(images[index]),
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 60,
                        height: 60,
                        color: Colors.white24,
                        child: const Icon(Icons.image_not_supported, 
                          color: Colors.white54, size: 20),
                      ),
                    )
                  else
                    CachedNetworkImage(
                      imageUrl: images[index],
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        width: 60,
                        height: 60,
                        color: Colors.white24,
                      ),
                      errorWidget: (_, __, ___) => Container(
                        width: 60,
                        height: 60,
                        color: Colors.white24,
                        child: const Icon(Icons.image_not_supported, 
                          color: Colors.white54, size: 20),
                      ),
                    ),
                  
                  // Uploading overlay
                  if (conversation.isUploading)
                    Container(
                      width: 60,
                      height: 60,
                      color: Colors.black38,
                      child: const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
  
  /// Build upload status indicator (clock, check, or error icon)
  Widget _buildUploadStatusIndicator(ChatConversation conversation) {
    IconData icon;
    String text;
    Color color = Colors.white70;
    
    if (conversation.isUploading) {
      icon = Icons.cloud_upload_outlined;
      text = 'Uploading...';
    } else if (conversation.isSending) {
      icon = Icons.schedule;
      text = 'Sending...';
    } else if (conversation.isFailed) {
      icon = Icons.error_outline;
      text = 'Failed. Tap to retry';
      color = Colors.white;
    } else {
      return const SizedBox.shrink();
    }
    
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: AppTextStyles.small.copyWith(
            color: color,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
  
  /// Retry sending a failed message
  Future<void> _retryMessage(ChatConversation conversation) async {
    if (!conversation.isFailed) return;
    
    print('🔄 [POST_CHAT] Retrying failed message: ${conversation.message}');
    
    // Remove the failed message
    setState(() {
      _conversations.removeWhere((c) => c.id == conversation.id);
    });
    
    // Re-add images if they were local
    if (conversation.hasLocalImages) {
      for (final path in conversation.localImagePaths!) {
        final file = File(path);
        if (await file.exists()) {
          _referenceImages.add(file);
        }
      }
    }
    
    // Retry sending
    await _sendMessage(conversation.message);
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primary.withOpacity(0.1),
            child: Icon(
              Icons.smart_toy,
              size: 18,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.7,
            ),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16).copyWith(
                bottomLeft: const Radius.circular(4),
              ),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Animated dots
                Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(0),
                _buildDot(1),
                _buildDot(2),
                    const SizedBox(width: 8),
                    Text(
                      'AI is working...',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                // Processing status
                if (_processingStatus.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isProcessingText)
                        _buildStatusChip('📝 Text', _isProcessingText),
                      if (_isProcessingText && _isProcessingImage)
                        const SizedBox(width: 8),
                      if (_isProcessingImage)
                        _buildStatusChip('🎨 Image', _isProcessingImage),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _processingStatus,
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatusChip(String label, bool isActive) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isActive 
            ? AppColors.primary.withOpacity(0.15) 
            : AppColors.divider,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isActive) ...[
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.small.copyWith(
              color: isActive ? AppColors.primary : AppColors.textSecondary,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 600 + (index * 200)),
      builder: (context, value, child) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppColors.textSecondary.withOpacity(0.3 + (value * 0.7)),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _quickActions.map((action) {
            final isSelected = _selectedQuickActionIds.contains(action.id);
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: Text(action.icon, style: const TextStyle(fontSize: 16)),
                label: Text(action.labelLao),
                selected: isSelected,
                onSelected: (_) => _toggleQuickAction(action),
                backgroundColor: AppColors.surface,
                selectedColor: AppColors.primary.withOpacity(0.2),
                labelStyle: AppTextStyles.small.copyWith(
                  color: isSelected ? AppColors.primary : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
                side: BorderSide(
                  color: isSelected ? AppColors.primary : AppColors.divider,
                  width: isSelected ? 1.5 : 1.0,
                ),
                checkmarkColor: AppColors.primary,
                showCheckmark: isSelected,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// Handle send button press - combines quick actions + manual text
  void _handleSendPressed() {
    if (_isSending) return;
    
    final combinedMessage = _buildCombinedMessage();
    if (combinedMessage.isNotEmpty) {
      _sendMessage(combinedMessage);
    }
  }

  Widget _buildMessageInput() {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.divider),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Show selected quick actions preview
          if (_selectedQuickActionIds.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: _quickActions
                    .where((a) => _selectedQuickActionIds.contains(a.id))
                    .map((action) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.primary.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(action.icon, style: const TextStyle(fontSize: 12)),
                              const SizedBox(width: 4),
                              Text(
                                action.labelLao,
                                style: AppTextStyles.small.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () => _toggleQuickAction(action),
                                child: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          // Reference images preview
          if (_referenceImages.isNotEmpty)
            Container(
              height: 80,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _referenceImages.length,
                itemBuilder: (context, index) {
                  return Container(
                    width: 80,
                    height: 80,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: Image.file(
                            _referenceImages[index],
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => _removeReferenceImage(index),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          // Input row with image picker and multiline text
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Image picker button (with upload indicator)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: _referenceImages.length >= 3 
                      ? AppColors.textSecondary.withOpacity(0.3)
                      : AppColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.divider),
                ),
                child: _isUploadingImages
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        icon: Icon(
                          Icons.add_photo_alternate_outlined,
                          color: _referenceImages.length >= 3 
                              ? AppColors.textSecondary 
                              : AppColors.primary,
                          size: 22,
                        ),
                        onPressed: (_isSending || _referenceImages.length >= 3) 
                            ? null 
                            : _pickReferenceImages,
                        tooltip: 'Add reference image (${_referenceImages.length}/3)',
                      ),
              ),
              const SizedBox(width: 8),
              // Multiline text input
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 120),
                child: TextField(
                  controller: _messageController,
                  focusNode: _focusNode,
                    maxLines: null,
                    minLines: 1,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                      hintText: 'Describe what you want to change...',
                    hintStyle: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                        fontSize: 14,
                    ),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: AppColors.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
                    ),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                        vertical: 10,
                    ),
                  ),
                    onChanged: (_) => setState(() {}),
                  enabled: !_isSending,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Send button
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: _isSending 
                      ? AppColors.textSecondary 
                      : (_canSend ? AppColors.primary : AppColors.textSecondary.withOpacity(0.5)),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: _isSending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send, color: Colors.white, size: 20),
                  onPressed: (_isSending || !_canSend) ? null : _handleSendPressed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

