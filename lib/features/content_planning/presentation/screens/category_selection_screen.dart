import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../brand/data/models/host_image_model.dart';
import '../../../brand/data/repositories/host_image_repository.dart';

class CategorySelectionScreen extends StatefulWidget {
  final List<String>? selectedProductIds;

  const CategorySelectionScreen({
    super.key,
    this.selectedProductIds,
  });

  @override
  State<CategorySelectionScreen> createState() => _CategorySelectionScreenState();
}

class _CategorySelectionScreenState extends State<CategorySelectionScreen> {
  final _repository = HostImageRepository();
  
  List<TemplateCategory> _categories = [];
  String? _selectedCategory;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await _repository.getTemplateCategories();
      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('ເລືອກໝວດໝູ່ສິນຄ້າ'),
      ),
      body: _buildBody(),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 16),
            Text('ເກີດຂໍ້ຜິດພາດ', style: AppTextStyles.bodyMedium),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _loadCategories,
              child: const Text('ລອງໃໝ່'),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Text(
            'ສິນຄ້າຂອງທ່ານຢູ່ໝວດໝູ່ໃດ?',
            style: AppTextStyles.h3,
          ),
          const SizedBox(height: 8),
          Text(
            'ການເລືອກໝວດໝູ່ຈະຊ່ວຍໃຫ້ AI ສ້າງເນື້ອຫາທີ່ເໝາະສົມກັບສິນຄ້າຂອງທ່ານ',
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Auto-detect hint
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, color: AppColors.primary, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'AI ຈະກວດຈັບໝວດໝູ່ອັດຕະໂນມັດຈາກຂໍ້ມູນສິນຄ້າ ແຕ່ທ່ານສາມາດເລືອກເອງໄດ້',
                    style: AppTextStyles.small.copyWith(color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Category grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final category = _categories[index];
              final isSelected = _selectedCategory == category.id;

              return _buildCategoryCard(category, isSelected);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(TemplateCategory category, bool isSelected) {
    return InkWell(
      onTap: () {
        setState(() {
          _selectedCategory = isSelected ? null : category.id;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withOpacity(0.1) : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.divider,
            width: isSelected ? 2 : 1,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              category.icon,
              style: const TextStyle(fontSize: 32),
            ),
            const SizedBox(height: 8),
            Text(
              category.name,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              category.nameEn,
              style: AppTextStyles.small.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            // Skip button
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  // Navigate to goals without category (auto-detect)
                  context.push(
                    '/content-planning/goals',
                    extra: {
                      'selectedProductIds': widget.selectedProductIds,
                      'category': null, // Will be auto-detected
                    },
                  );
                },
                child: const Text('ຂ້າມ (ອັດຕະໂນມັດ)'),
              ),
            ),
            const SizedBox(width: 12),
            // Continue button
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _selectedCategory != null
                    ? () {
                        context.push(
                          '/content-planning/goals',
                          extra: {
                            'selectedProductIds': widget.selectedProductIds,
                            'category': _selectedCategory,
                          },
                        );
                      }
                    : null,
                child: Text(_selectedCategory != null ? 'ຕໍ່ໄປ →' : 'ເລືອກໝວດໝູ່'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

