import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import 'subscription_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _brandName = '';
  String _brandIndustry = '';
  String _phoneNumber = '';
  String? _logoUrl;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final storage = SecureStorage();
    final phone = await storage.getPhoneNumber();

    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current');

      if (response.data != null) {
        final brandData = response.data;
        setState(() {
          _phoneNumber = phone ?? '';
          _brandName = brandData['name'] ?? 'My Brand';
          _brandIndustry = brandData['industry'] ?? 'General';
          _logoUrl = brandData['logo_url'];
        });
      }
    } catch (e) {
      print('ERROR - Loading brand info: $e');
      setState(() {
        _phoneNumber = phone ?? '';
        _brandName = 'My Brand';
        _brandIndustry = 'General';
      });
    }
  }

  Future<void> _logout() async {
    final storage = SecureStorage();
    await storage.clearAll();
    if (mounted) {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Brand Card - Tappable to edit
          Card(
            child: InkWell(
              onTap: () async {
                await context.push('/brand/current/edit');
                _loadUserInfo(); // Reload after edit
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Brand Logo/Avatar
                    (_logoUrl != null && _logoUrl!.isNotEmpty)
                        ? ClipOval(
                            child: CachedNetworkImage(
                              imageUrl: _logoUrl!,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => CircleAvatar(
                                radius: 32,
                                backgroundColor: AppColors.primary,
                                child: Text(
                                  _brandName.isNotEmpty
                                      ? _brandName[0].toUpperCase()
                                      : 'B',
                                  style: AppTextStyles.h2
                                      .copyWith(color: Colors.white),
                                ),
                              ),
                              errorWidget: (context, url, error) =>
                                  CircleAvatar(
                                radius: 32,
                                backgroundColor: AppColors.primary,
                                child: Text(
                                  _brandName.isNotEmpty
                                      ? _brandName[0].toUpperCase()
                                      : 'B',
                                  style: AppTextStyles.h2
                                      .copyWith(color: Colors.white),
                                ),
                              ),
                            ),
                          )
                        : CircleAvatar(
                            radius: 32,
                            backgroundColor: AppColors.primary,
                            child: Text(
                              _brandName.isNotEmpty
                                  ? _brandName[0].toUpperCase()
                                  : 'B',
                              style: AppTextStyles.h2
                                  .copyWith(color: Colors.white),
                            ),
                          ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_brandName, style: AppTextStyles.h3),
                          const SizedBox(height: 4),
                          Text(
                            _brandIndustry,
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            _phoneNumber,
                            style: AppTextStyles.small.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right,
                        color: AppColors.textSecondary),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Catalog Section
          Text('CATALOG', style: AppTextStyles.caption),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.inventory_2,
            title: 'Products',
            subtitle: 'Manage your product catalog',
            onTap: () => context.push('/products'),
          ),
          const SizedBox(height: 24),

          // AI Content Section
          Text('AI CONTENT', style: AppTextStyles.caption),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.person_pin,
            title: 'Host/Presenter Images',
            subtitle: 'Add presenter photos for realistic AI content',
            onTap: () => context.push('/host-images'),
          ),
          const SizedBox(height: 24),

          // Integrations Section
          Text('INTEGRATIONS', style: AppTextStyles.caption),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.link,
            title: 'Social Accounts',
            subtitle: 'Facebook, TikTok connections',
            onTap: () => context.push('/connect-accounts'),
          ),
          _buildSettingsTile(
            icon: Icons.payment,
            title: 'Payment Settings',
            subtitle: 'BCEL, Phapay integration',
            onTap: () {
              AppSnackBar.showInfo(context, 'Payment settings coming soon');
            },
          ),
          const SizedBox(height: 24),

          // AI Settings Section
          Text('AI SETTINGS', style: AppTextStyles.caption),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.smart_toy,
            title: 'Chatbot Settings',
            subtitle: 'Response style, operating hours',
            onTap: () {
              AppSnackBar.showInfo(context, 'AI settings coming soon');
            },
          ),
          const SizedBox(height: 24),

          // Account Section
          Text('ACCOUNT', style: AppTextStyles.caption),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.diamond,
            title: 'Subscription',
            subtitle: 'Manage your plan',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SubscriptionScreen(),
                ),
              );
            },
          ),
          _buildSettingsTile(
            icon: Icons.help_outline,
            title: 'Help & Support',
            subtitle: 'Get help using the app',
            onTap: () {
              AppSnackBar.showInfo(context, 'Help center coming soon');
            },
          ),
          _buildSettingsTile(
            icon: Icons.info_outline,
            title: 'About',
            subtitle: 'App version and info',
            onTap: () {
              _showAboutDialog();
            },
          ),
          const SizedBox(height: 24),

          // Logout Button
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout, color: AppColors.error),
            label:
                const Text('Log Out', style: TextStyle(color: AppColors.error)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.error),
            ),
          ),
          const SizedBox(height: 32),

          // Version
          Center(
            child: Text(
              'Version 1.1.0',
              style: AppTextStyles.small.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppColors.primary),
        ),
        title: Text(title, style: AppTextStyles.bodyMedium),
        subtitle: Text(
          subtitle,
          style: AppTextStyles.small.copyWith(color: AppColors.textSecondary),
        ),
        trailing:
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        onTap: onTap,
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('About'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AI Business Assistant',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Your all-in-one AI-powered business management app. '
              'Automate content creation, manage orders, and let AI handle customer conversations.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Text(
              'Version 1.1.0',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
