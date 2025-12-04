import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

enum DialogType { success, error, warning, info }

class AppDialog {
  static Future<void> show({
    required BuildContext context,
    required DialogType type,
    required String title,
    required String message,
    String? primaryButtonText,
    VoidCallback? onPrimaryPressed,
    String? secondaryButtonText,
    VoidCallback? onSecondaryPressed,
    bool barrierDismissible = true,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            _getIcon(type),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppTextStyles.h3,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: AppTextStyles.body.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          if (secondaryButtonText != null)
            TextButton(
              onPressed: onSecondaryPressed ?? () => Navigator.pop(context),
              child: Text(secondaryButtonText),
            ),
          ElevatedButton(
            onPressed: onPrimaryPressed ?? () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: _getButtonColor(type),
            ),
            child: Text(primaryButtonText ?? 'OK'),
          ),
        ],
      ),
    );
  }

  static Future<void> showError({
    required BuildContext context,
    String? title,
    required String message,
    String? buttonText,
    VoidCallback? onPressed,
  }) {
    return show(
      context: context,
      type: DialogType.error,
      title: title ?? 'Error',
      message: message,
      primaryButtonText: buttonText ?? 'OK',
      onPrimaryPressed: onPressed,
    );
  }

  static Future<void> showSuccess({
    required BuildContext context,
    String? title,
    required String message,
    String? buttonText,
    VoidCallback? onPressed,
  }) {
    return show(
      context: context,
      type: DialogType.success,
      title: title ?? 'Success',
      message: message,
      primaryButtonText: buttonText ?? 'OK',
      onPrimaryPressed: onPressed,
    );
  }

  static Future<void> showWarning({
    required BuildContext context,
    String? title,
    required String message,
    String? buttonText,
    VoidCallback? onPressed,
  }) {
    return show(
      context: context,
      type: DialogType.warning,
      title: title ?? 'Warning',
      message: message,
      primaryButtonText: buttonText ?? 'OK',
      onPrimaryPressed: onPressed,
    );
  }

  static Future<bool> showConfirm({
    required BuildContext context,
    required String title,
    required String message,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    DialogType type = DialogType.warning,
    bool isDestructive = false,
  }) async {
    final effectiveType = isDestructive ? DialogType.error : type;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            _getIcon(effectiveType),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppTextStyles.h3,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: AppTextStyles.body.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancelText),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDestructive
                  ? AppColors.error
                  : _getButtonColor(effectiveType),
            ),
            child: Text(confirmText),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  static Widget _getIcon(DialogType type) {
    switch (type) {
      case DialogType.success:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.success.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check_circle,
            color: AppColors.success,
            size: 24,
          ),
        );
      case DialogType.error:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.error.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.error,
            color: AppColors.error,
            size: 24,
          ),
        );
      case DialogType.warning:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.warning.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.warning,
            color: AppColors.warning,
            size: 24,
          ),
        );
      case DialogType.info:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.info,
            color: AppColors.primary,
            size: 24,
          ),
        );
    }
  }

  static Color _getButtonColor(DialogType type) {
    switch (type) {
      case DialogType.success:
        return AppColors.success;
      case DialogType.error:
        return AppColors.error;
      case DialogType.warning:
        return AppColors.warning;
      case DialogType.info:
        return AppColors.primary;
    }
  }
}
