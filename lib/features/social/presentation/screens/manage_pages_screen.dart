import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../data/models/social_page_model.dart';
import '../../data/providers/social_connections_provider.dart';

/// Screen for managing connected Facebook/Instagram pages
class ManagePagesScreen extends ConsumerStatefulWidget {
  final String platform; // 'facebook' or 'all'

  const ManagePagesScreen({
    super.key,
    this.platform = 'all',
  });

  @override
  ConsumerState<ManagePagesScreen> createState() => _ManagePagesScreenState();
}

class _ManagePagesScreenState extends ConsumerState<ManagePagesScreen> {
  @override
  void initState() {
    super.initState();
    // Load connections when screen initializes
    Future.microtask(() {
      ref.read(socialConnectionsProvider.notifier).loadConnections();
    });
  }

  Future<void> _updatePageSettings(
    PageConnection connection, {
    bool? aiEnabled,
    bool? autoPostEnabled,
  }) async {
    final success =
        await ref.read(socialConnectionsProvider.notifier).updatePageSettings(
              connection.connectionId,
              aiEnabled: aiEnabled,
              autoPostEnabled: autoPostEnabled,
            );

    if (success && mounted) {
      AppSnackBar.showSuccess(context, 'Settings updated');
    }
  }

  Future<void> _disconnectPage(PageConnection connection) async {
    // Check if this is a Facebook page with linked Instagram
    final state = ref.read(socialConnectionsProvider);
    final hasLinkedInstagram = connection.isFacebook &&
        state.connections.any(
          (c) => c.linkedFacebookPageId == connection.pageId,
        );

    String message =
        'Are you sure you want to disconnect ${connection.pageName}?';
    if (hasLinkedInstagram) {
      message += '\n\nThis will also disconnect the linked Instagram account.';
    }

    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Disconnect Page?',
      message: message,
      confirmText: 'Disconnect',
      cancelText: 'Cancel',
      isDestructive: true,
    );

    if (!confirmed) return;

    final success =
        await ref.read(socialConnectionsProvider.notifier).disconnectPage(
              connection.connectionId,
              disconnectLinkedInstagram: hasLinkedInstagram,
            );

    if (success && mounted) {
      AppSnackBar.showSuccess(context, '${connection.pageName} disconnected');
    }
  }

  Future<void> _reconnectPage(PageConnection connection) async {
    // Navigate back to connect flow with reconnection context
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    // Watch the state from Riverpod
    final state = ref.watch(socialConnectionsProvider);
    final allConnections = state.connections;
    final isLoading = state.isLoading;

    // Filter based on platform
    List<PageConnection> connections;
    if (widget.platform == 'all') {
      connections = allConnections;
    } else {
      connections =
          allConnections.where((c) => c.platform == widget.platform).toList();
    }

    final facebookPages = connections.where((c) => c.isFacebook).toList();
    final instagramAccounts = connections.where((c) => c.isInstagram).toList();
    final expiredConnections = connections.where((c) => c.isExpired).toList();

    // Listen for errors
    ref.listen<SocialConnectionsState>(socialConnectionsProvider, (prev, next) {
      if (next.error != null && prev?.error != next.error) {
        AppSnackBar.showError(context, next.error!);
        ref.read(socialConnectionsProvider.notifier).clearError();
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Manage Pages'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => ref
                  .read(socialConnectionsProvider.notifier)
                  .loadConnections(),
              child: connections.isEmpty
                  ? _buildEmptyState()
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        // Expired Connections Warning
                        if (expiredConnections.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.warning.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded,
                                    color: AppColors.warning),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '${expiredConnections.length} connection${expiredConnections.length > 1 ? 's' : ''} need${expiredConnections.length == 1 ? 's' : ''} to be reconnected',
                                    style: AppTextStyles.body.copyWith(
                                      color: AppColors.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],

                        // Facebook Pages Section
                        if (facebookPages.isNotEmpty) ...[
                          _buildSectionHeader(
                            'Facebook Pages',
                            Icons.facebook,
                            const Color(0xFF1877F2),
                            facebookPages.length,
                          ),
                          const SizedBox(height: 12),
                          ...facebookPages.map(_buildPageCard),
                          const SizedBox(height: 24),
                        ],

                        // Instagram Accounts Section
                        if (instagramAccounts.isNotEmpty) ...[
                          _buildSectionHeader(
                            'Instagram Accounts',
                            Icons.camera_alt,
                            const Color(0xFFE4405F),
                            instagramAccounts.length,
                          ),
                          const SizedBox(height: 12),
                          ...instagramAccounts.map(_buildPageCard),
                          const SizedBox(height: 24),
                        ],

                        // Add More Button
                        OutlinedButton.icon(
                          onPressed: () =>
                              context.pop(), // Go back to connect more
                          icon: const Icon(Icons.add),
                          label: const Text('Add More Pages'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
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
              Icons.link_off,
              size: 64,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              'No Connected Pages',
              style: AppTextStyles.h3,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Connect your Facebook Pages and Instagram accounts to enable AI chatbot and auto-posting.',
              style: AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.add),
              label: const Text('Connect Pages'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    String title,
    IconData icon,
    Color color,
    int count,
  ) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Text(title, style: AppTextStyles.bodyMedium),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            count.toString(),
            style: AppTextStyles.small.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPageCard(PageConnection connection) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: connection.isExpired
            ? BorderSide(color: AppColors.warning, width: 2)
            : BorderSide.none,
      ),
      child: Column(
        children: [
          // Page Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Page Picture
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: connection.pictureUrl != null &&
                          connection.pictureUrl!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: connection.pictureUrl!,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          placeholder: (_, __) =>
                              _buildPlaceholder(connection.platform),
                          errorWidget: (_, __, ___) =>
                              _buildPlaceholder(connection.platform),
                        )
                      : _buildPlaceholder(connection.platform),
                ),
                const SizedBox(width: 12),

                // Page Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        connection.pageName,
                        style: AppTextStyles.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      if (connection.category != null)
                        Text(
                          connection.category!,
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      if (connection.followersCount != null &&
                          connection.followersCount! > 0)
                        Text(
                          '${_formatNumber(connection.followersCount!)} followers',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),

                // Status
                _buildStatusBadge(connection),
              ],
            ),
          ),

          // Divider
          Divider(height: 1, color: AppColors.divider),

          // Settings
          if (connection.isConnected) ...[
            // AI Chatbot Toggle
            SwitchListTile(
              title: Row(
                children: [
                  Icon(Icons.smart_toy_outlined,
                      size: 20, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Text('AI Chatbot'),
                ],
              ),
              subtitle: Text(
                'Auto-reply to messages with AI',
                style: AppTextStyles.small.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              value: connection.aiEnabled,
              onChanged: (value) =>
                  _updatePageSettings(connection, aiEnabled: value),
              activeColor: AppColors.primary,
            ),

            Divider(height: 1, color: AppColors.divider),

            // Auto-Post Toggle
            SwitchListTile(
              title: Row(
                children: [
                  Icon(Icons.schedule_outlined,
                      size: 20, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Text('Auto-Posting'),
                ],
              ),
              subtitle: Text(
                'Automatically publish scheduled posts',
                style: AppTextStyles.small.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              value: connection.autoPostEnabled,
              onChanged: (value) =>
                  _updatePageSettings(connection, autoPostEnabled: value),
              activeColor: AppColors.primary,
            ),

            Divider(height: 1, color: AppColors.divider),

            // Stats (if available)
            if (connection.stats != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      Icons.chat_bubble_outline,
                      '${connection.stats!.messagesToday}',
                      'Messages',
                    ),
                    _buildStatItem(
                      Icons.schedule,
                      '${connection.stats!.postsScheduled}',
                      'Scheduled',
                    ),
                    _buildStatItem(
                      Icons.shopping_cart_outlined,
                      '${connection.stats!.ordersFromChat}',
                      'Orders',
                    ),
                  ],
                ),
              ),

            Divider(height: 1, color: AppColors.divider),
          ],

          // Actions
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (connection.isExpired)
                  TextButton.icon(
                    onPressed: () => _reconnectPage(connection),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reconnect'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.warning,
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () => _disconnectPage(connection),
                    icon: const Icon(Icons.link_off),
                    label: const Text('Disconnect'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholder(String platform) {
    final color = platform == 'instagram'
        ? const Color(0xFFE4405F)
        : const Color(0xFF1877F2);
    final icon = platform == 'instagram' ? Icons.camera_alt : Icons.facebook;

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: color),
    );
  }

  Widget _buildStatusBadge(PageConnection connection) {
    Color bgColor;
    Color textColor;
    String text;

    if (connection.isExpired) {
      bgColor = AppColors.warning.withOpacity(0.1);
      textColor = AppColors.warning;
      text = 'Expired';
    } else if (connection.hasError) {
      bgColor = AppColors.error.withOpacity(0.1);
      textColor = AppColors.error;
      text = 'Error';
    } else {
      bgColor = AppColors.success.withOpacity(0.1);
      textColor = AppColors.success;
      text = 'Active';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: AppTextStyles.small.copyWith(
          color: textColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(height: 4),
        Text(value, style: AppTextStyles.bodyMedium),
        Text(
          label,
          style: AppTextStyles.small.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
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
