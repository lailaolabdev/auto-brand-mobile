import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../data/models/social_page_model.dart';
import '../../data/providers/social_connections_provider.dart';

/// Screen for selecting Facebook Pages and Instagram accounts to connect
class PageSelectionScreen extends ConsumerStatefulWidget {
  final String accessToken;
  final String? userName;

  const PageSelectionScreen({
    super.key,
    required this.accessToken,
    this.userName,
  });

  @override
  ConsumerState<PageSelectionScreen> createState() =>
      _PageSelectionScreenState();
}

class _PageSelectionScreenState extends ConsumerState<PageSelectionScreen> {
  bool _isConnecting = false;
  bool _isDisposed = false; // Track disposal state
  final Set<String> _selectedPageIds = {};
  final Map<String, bool> _instagramSelection = {};

  @override
  void initState() {
    super.initState();
    // Load available pages when screen initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) {
        ref.read(availablePagesProvider.notifier).loadAvailablePages(
              widget.accessToken,
            );
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    // Don't call ref.read() here - it can cause issues
    // The provider will be cleared when we navigate away naturally
    super.dispose();
  }

  void _togglePageSelection(FacebookPage page) {
    if (page.isConnected || _isDisposed) return;

    setState(() {
      if (_selectedPageIds.contains(page.pageId)) {
        _selectedPageIds.remove(page.pageId);
        _instagramSelection.remove(page.pageId);
      } else {
        _selectedPageIds.add(page.pageId);
        if (page.hasInstagram && !page.instagramAccount!.isConnected) {
          _instagramSelection[page.pageId] = true;
        }
      }
    });
  }

  void _toggleInstagramSelection(String pageId) {
    if (_isDisposed) return;
    setState(() {
      _instagramSelection[pageId] = !(_instagramSelection[pageId] ?? false);
    });
  }

  Future<void> _connectSelectedPages() async {
    if (_selectedPageIds.isEmpty || _isDisposed) {
      if (!_isDisposed) {
        AppSnackBar.showInfo(context, 'Please select at least one page');
      }
      return;
    }

    setState(() => _isConnecting = true);

    try {
      final pages = _selectedPageIds.map((pageId) {
        return PageToConnect(
          pageId: pageId,
          connectInstagram: _instagramSelection[pageId] ?? true,
        );
      }).toList();

      final success =
          await ref.read(socialConnectionsProvider.notifier).connectPages(
                accessToken: widget.accessToken,
                pages: pages,
              );

      // Check mounted AND not disposed before UI updates
      if (success && mounted && !_isDisposed) {
        // Clear available pages before navigating
        ref.read(availablePagesProvider.notifier).clear();
        // Pop back with success
        context.pop(true);
      } else if (mounted && !_isDisposed) {
        AppSnackBar.showError(context, 'Failed to connect pages');
      }
    } finally {
      if (mounted && !_isDisposed) {
        setState(() => _isConnecting = false);
      }
    }
  }

  int get _totalSelectedInstagram {
    int count = 0;
    for (final pageId in _selectedPageIds) {
      if (_instagramSelection[pageId] == true) count++;
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    // Watch the available pages state
    final state = ref.watch(availablePagesProvider);
    final pages = state.pages;
    final isLoading = state.isLoading;
    final error = state.error;
    final userName = state.userName ?? widget.userName;

    // Handle errors - but only if not disposed
    if (error != null && !_isDisposed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isDisposed) {
          AppSnackBar.showError(context, error);
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted && !_isDisposed) context.pop();
          });
        }
      });
    }

    // Pre-select pages that are not already connected (on first load)
    if (!isLoading && pages.isNotEmpty && _selectedPageIds.isEmpty) {
      for (final page in pages) {
        if (!page.isConnected) {
          _selectedPageIds.add(page.pageId);
          if (page.hasInstagram && !page.instagramAccount!.isConnected) {
            _instagramSelection[page.pageId] = true;
          }
        }
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Select Pages'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            ref.read(availablePagesProvider.notifier).clear();
            context.pop();
          },
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? _buildErrorState(error)
              : Column(
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.all(16),
                      color: AppColors.primary.withOpacity(0.1),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppColors.primary,
                            child:
                                const Icon(Icons.facebook, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Logged in as ${userName ?? 'Facebook User'}',
                                  style: AppTextStyles.bodyMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Select pages to connect with AI chatbot',
                                  style: AppTextStyles.small.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Pages List
                    Expanded(
                      child: pages.isEmpty
                          ? _buildEmptyState()
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: pages.length,
                              itemBuilder: (context, index) {
                                return _buildPageCard(pages[index]);
                              },
                            ),
                    ),

                    // Bottom Action Bar
                    if (pages.isNotEmpty) _buildBottomBar(),
                  ],
                ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: AppColors.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Failed to Load Pages',
              style: AppTextStyles.h3,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                ref.read(availablePagesProvider.notifier).clear();
                context.pop();
              },
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pages_outlined,
              size: 64,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              'No Facebook Pages Found',
              style: AppTextStyles.h3,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'You need to create a Facebook Page first to use the AI chatbot and auto-posting features.',
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () {
                // TODO: Open Facebook page creation URL
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Facebook Page'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageCard(FacebookPage page) {
    final isSelected = _selectedPageIds.contains(page.pageId);
    final instagramEnabled = _instagramSelection[page.pageId] ?? false;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? AppColors.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () => _togglePageSelection(page),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              // Facebook Page Row
              Row(
                children: [
                  // Checkbox
                  Checkbox(
                    value: isSelected || page.isConnected,
                    onChanged: page.isConnected
                        ? null
                        : (_) => _togglePageSelection(page),
                    activeColor: page.isConnected
                        ? AppColors.success
                        : AppColors.primary,
                  ),

                  // Page Picture
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child:
                        page.pictureUrl != null && page.pictureUrl!.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: page.pictureUrl!,
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => _buildPagePlaceholder(),
                                errorWidget: (_, __, ___) =>
                                    _buildPagePlaceholder(),
                              )
                            : _buildPagePlaceholder(),
                  ),
                  const SizedBox(width: 12),

                  // Page Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.facebook,
                                size: 16, color: Color(0xFF1877F2)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                page.name,
                                style: AppTextStyles.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          page.category ?? 'Facebook Page',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (page.followersCount > 0) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${_formatNumber(page.followersCount)} followers',
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Status badge
                  if (page.isConnected)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Connected',
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),

              // Instagram Section (if available)
              if (page.hasInstagram &&
                  isSelected &&
                  !page.instagramAccount!.isConnected) ...[
                const Divider(height: 24),
                Row(
                  children: [
                    const SizedBox(width: 48), // Align with page content
                    Checkbox(
                      value: instagramEnabled,
                      onChanged: (_) => _toggleInstagramSelection(page.pageId),
                      activeColor: const Color(0xFFE4405F),
                    ),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFF58529),
                            Color(0xFFDD2A7B),
                            Color(0xFF8134AF),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '@${page.instagramAccount!.username}',
                            style: AppTextStyles.bodyMedium,
                          ),
                          Text(
                            'Linked Instagram • ${_formatNumber(page.instagramAccount!.followersCount)} followers',
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ] else if (page.hasInstagram &&
                  page.instagramAccount!.isConnected) ...[
                const Divider(height: 24),
                Row(
                  children: [
                    const SizedBox(width: 48),
                    Icon(Icons.check_circle,
                        size: 20, color: AppColors.success),
                    const SizedBox(width: 8),
                    Text(
                      '@${page.instagramAccount!.username} already connected',
                      style: AppTextStyles.small.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPagePlaceholder() {
    return Container(
      width: 48,
      height: 48,
      color: AppColors.surface,
      child: Icon(
        Icons.business,
        color: AppColors.textSecondary,
      ),
    );
  }

  Widget _buildBottomBar() {
    final selectedCount = _selectedPageIds.length;
    final igCount = _totalSelectedInstagram;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Selection Summary
            if (selectedCount > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '$selectedCount page${selectedCount > 1 ? 's' : ''} selected${igCount > 0 ? ' + $igCount Instagram' : ''}',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),

            // Connect Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isConnecting || selectedCount == 0
                    ? null
                    : _connectSelectedPages,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isConnecting
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        selectedCount == 0
                            ? 'Select Pages to Connect'
                            : 'Connect ${selectedCount > 1 ? '$selectedCount Pages' : 'Page'}',
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toString();
  }
}
