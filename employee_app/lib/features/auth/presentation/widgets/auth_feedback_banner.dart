import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

enum AuthFeedbackType { error, success, info }

class AuthFeedbackBanner extends StatelessWidget {
  const AuthFeedbackBanner({
    super.key,
    required this.message,
    required this.type,
  });

  final String message;
  final AuthFeedbackType type;

  Color get _color {
    switch (type) {
      case AuthFeedbackType.error:
        return AppColors.error;
      case AuthFeedbackType.success:
        return AppColors.success;
      case AuthFeedbackType.info:
        return AppColors.info;
    }
  }

  IconData get _icon {
    switch (type) {
      case AuthFeedbackType.error:
        return Icons.error_outline_rounded;
      case AuthFeedbackType.success:
        return Icons.check_circle_outline_rounded;
      case AuthFeedbackType.info:
        return Icons.info_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon, color: color, size: 20),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
