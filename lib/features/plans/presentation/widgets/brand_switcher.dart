import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../../shared/widgets/app_snackbar.dart';

class BrandSwitcher extends StatefulWidget {
  final String currentBrandId;
  final String currentBrandName;
  final VoidCallback onBrandChanged;

  const BrandSwitcher({
    super.key,
    required this.currentBrandId,
    required this.currentBrandName,
    required this.onBrandChanged,
  });

  @override
  State<BrandSwitcher> createState() => _BrandSwitcherState();
}

class _BrandSwitcherState extends State<BrandSwitcher> {
  List<Map<String, dynamic>> _brands = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadBrands();
  }

  Future<void> _loadBrands() async {
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/brands');

      // Safe null check for response data
      if (response.data == null) {
        print('BrandSwitcher: response.data is null');
        if (mounted) setState(() => _brands = []);
        return;
      }

      // Handle multiple response formats from API
      List brandsData = [];

      if (response.data is List) {
        // Format 1: Direct array [{brand1}, {brand2}]
        brandsData = response.data as List;
      } else if (response.data is Map) {
        final map = response.data as Map<String, dynamic>;
        if (map['data'] is List) {
          // Format 2: {"data": [{brand1}, {brand2}]}
          brandsData = map['data'] as List;
        } else if (map['brands'] is List) {
          // Format 3: {"brands": [{brand1}, {brand2}]}
          brandsData = map['brands'] as List;
        } else {
          // Format 4: Single brand as object - wrap in list
          // Check if it has an 'id' field (looks like a brand)
          if (map.containsKey('id') && map.containsKey('name')) {
            brandsData = [map];
          }
        }
      }

      if (mounted) {
        setState(() {
          _brands = brandsData
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
        });
        print('BrandSwitcher: Loaded ${_brands.length} brands');
        // DEBUG: Log all brand names and IDs to detect duplicates
        for (var brand in _brands) {
          print('  - ${brand['name']} (ID: ${brand['id']})');
        }
      }
    } catch (e) {
      print('ERROR - Loading brands: $e');
      if (mounted) {
        setState(() => _brands = []);
      }
    }
  }

  Future<void> _selectBrand(Map<String, dynamic> brand) async {
    setState(() => _isLoading = true);

    try {
      final dio = DioClient().dio;
      await dio.post('/brands/${brand['id']}/select');

      // Save to storage
      final storage = SecureStorage();
      await storage.saveCurrentBrandId(brand['id']);

      if (mounted) {
        Navigator.pop(context);
        widget.onBrandChanged();
        AppSnackBar.showSuccess(context, 'Switched to ${brand['name']}');
      }
    } catch (e) {
      print('ERROR - Switching brand: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to switch brand');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showBrandSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _buildBrandSelectorSheet(),
    );
  }

  Widget _buildBrandSelectorSheet() {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(Icons.business, color: AppColors.primary),
                const SizedBox(width: 12),
                Text('Switch Brand', style: AppTextStyles.h3),
              ],
            ),
          ),

          const Divider(height: 1),

          // Brand list
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _brands.length + 1,
              itemBuilder: (context, index) {
                if (index == _brands.length) {
                  // Create new brand option
                  return ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.add,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Create New Brand',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      // TODO: Navigate to brand creation
                      AppSnackBar.showInfo(
                        context,
                        'Brand creation coming soon',
                      );
                    },
                  );
                }

                final brand = _brands[index];
                final brandName = brand['name'] as String? ?? 'Unknown';
                final brandId = brand['id'] as String? ?? '';
                final logoUrl = brand['logo_url'] as String?;
                final industry = brand['industry'] as String?;
                final isCurrent = brandId == widget.currentBrandId;

                // Show last 8 chars of ID for debugging duplicate names
                final idSuffix = brandId.length > 8 
                    ? brandId.substring(brandId.length - 8) 
                    : brandId;

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        isCurrent ? AppColors.primary : AppColors.surface,
                    child: logoUrl != null && logoUrl.isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              logoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _buildBrandInitial(brandName),
                            ),
                          )
                        : _buildBrandInitial(brandName),
                  ),
                  title: Text(
                    brandName,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  subtitle: Text(
                    '${industry ?? 'No industry set'} • ID: $idSuffix',
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: isCurrent
                      ? Icon(Icons.check_circle, color: AppColors.success)
                      : null,
                  onTap: isCurrent ? null : () => _selectBrand(brand),
                );
              },
            ),
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildBrandInitial(String name) {
    return Text(
      name.isNotEmpty ? name[0].toUpperCase() : 'B',
      style: AppTextStyles.bodyMedium.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _isLoading ? null : _showBrandSelector,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.business,
              size: 20,
              color: AppColors.primary,
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                widget.currentBrandName,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            _isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.keyboard_arrow_down,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
          ],
        ),
      ),
    );
  }
}
