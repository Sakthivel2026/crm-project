import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum CrmStatusType {
  pending,
  called,
  followUp,
  completed,
  overdue,
  notInterested;

  String get defaultLabel {
    switch (this) {
      case CrmStatusType.pending:
        return 'Pending';
      case CrmStatusType.called:
        return 'Called';
      case CrmStatusType.followUp:
        return 'Follow-up';
      case CrmStatusType.completed:
        return 'Completed';
      case CrmStatusType.overdue:
        return 'Overdue';
      case CrmStatusType.notInterested:
        return 'Not Interested';
    }
  }

  Color get foregroundColor {
    switch (this) {
      case CrmStatusType.pending:
        return AppColors.statusPending;
      case CrmStatusType.called:
        return AppColors.statusCalled;
      case CrmStatusType.followUp:
        return AppColors.statusFollowUp;
      case CrmStatusType.completed:
        return AppColors.statusCompleted;
      case CrmStatusType.overdue:
        return AppColors.statusOverdue;
      case CrmStatusType.notInterested:
        return AppColors.statusNotInterested;
    }
  }

  Color get backgroundColor {
    switch (this) {
      case CrmStatusType.pending:
        return AppColors.statusPendingBg;
      case CrmStatusType.called:
        return AppColors.statusCalledBg;
      case CrmStatusType.followUp:
        return AppColors.statusFollowUpBg;
      case CrmStatusType.completed:
        return AppColors.statusCompletedBg;
      case CrmStatusType.overdue:
        return AppColors.statusOverdueBg;
      case CrmStatusType.notInterested:
        return AppColors.statusNotInterestedBg;
    }
  }
}

class CrmStatusBadge extends StatelessWidget {
  const CrmStatusBadge({
    super.key,
    required this.status,
    this.label,
    this.showDot = true,
  });

  final CrmStatusType status;
  final String? label;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final fg = status.foregroundColor;
    final bg = status.backgroundColor;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: AppSpacing.xs + 1,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label ?? status.defaultLabel,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
