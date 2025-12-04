import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../core/network/dio_client.dart';
import 'connect_accounts_screen.dart';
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
  String? _brandId;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final storage = SecureStorage();
    final phone = await storage.getPhoneNumber();

    try {
      // Load current brand from API
      final dio = DioClient().dio;
      final response = await dio.get('/brands/current');

      if (response.data != null) {
        final brandData = response.data;
        setState(() {
          _phoneNumber = phone ?? '';
          _brandName = brandData['name'] ?? 'My Brand';
          _brandIndustry = brandData['industry'] ?? '';
          _brandId = brandData['id'];
        });
      }
    } catch (e) {
      print('ERROR - Loading brand info: $e');
      // Fallback to stored phone number
      setState(() {
        _phoneNumber = phone ?? '';
        _brandName = 'My Brand';
        _brandIndustry = '';
      });
    }
  }

  void _navigateToBrandProfile() {
    if (_brandId != null) {
      context.push('/brand/$_brandId/edit');
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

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
          // Brand Profile Card - Tappable to edit
          Card(
            child: InkWell(
              onTap: _navigateToBrandProfile,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        _brandName.isNotEmpty
                            ? _brandName[0].toUpperCase()
                            : 'B',
                        style: AppTextStyles.h2.copyWith(color: Colors.white),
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
                            _phoneNumber,
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (_brandIndustry.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              _brandIndustry,
                              style: AppTextStyles.small.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Tap to edit brand profile',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Brand Settings
          Text('BRAND', style: AppTextStyles.caption),
          const SizedBox(height: 8),

          _buildSettingsTile(
            icon: Icons.link,
            title: 'Connect Accounts',
            subtitle: 'Manage social media connections',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ConnectAccountsScreen(),
                ),
              );
            },
          ),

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

          const SizedBox(height: 24),

          // App Settings
          Text('APP', style: AppTextStyles.caption),
          const SizedBox(height: 8),

          _buildSettingsTile(
            icon: Icons.help_outline,
            title: 'Help & Support',
            subtitle: 'Get help using the app',
            onTap: () {
              // TODO: Navigate to help screen
            },
          ),

          _buildSettingsTile(
            icon: Icons.info_outline,
            title: 'About',
            subtitle: 'App information and terms',
            onTap: () {
              _showAboutDialog();
            },
          ),

          const SizedBox(height: 24),

          // Logout Button
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('Log Out', style: TextStyle(color: Colors.red)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.red),
            ),
          ),

          const SizedBox(height: 32),

          // Version
          Center(
            child: Text(
              'Version 1.0.0',
              style: AppTextStyles.small.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.auto_awesome, color: AppColors.primary),
            const SizedBox(width: 12),
            const Text('Auto Brand'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AI-powered content planning for your brand.',
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 16),
            Text(
              'Version 1.0.0',
              style: AppTextStyles.small.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '© 2025 Digital Artisan',
              style: AppTextStyles.small.copyWith(
                color: AppColors.textSecondary,
              ),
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

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool highlight = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: highlight ? AppColors.primary.withOpacity(0.1) : null,
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title, style: AppTextStyles.bodyMedium),
        subtitle: Text(subtitle, style: AppTextStyles.small),
        trailing: Icon(
          Icons.chevron_right,
          color: highlight ? AppColors.primary : null,
        ),
        onTap: onTap,
      ),
    );
  }
}
