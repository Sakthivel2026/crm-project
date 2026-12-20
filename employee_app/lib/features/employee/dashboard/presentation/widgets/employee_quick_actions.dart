import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';

class EmployeeQuickActions extends StatelessWidget {
  const EmployeeQuickActions({
    super.key,
    required this.onMyLeadsTap,
    required this.onMakeCallTap,
    required this.onFollowUpsTap,
    required this.onMyTasksTap,
    required this.onCustomersTap,
  });

  final VoidCallback onMyLeadsTap;
  final VoidCallback onMakeCallTap;
  final VoidCallback onFollowUpsTap;
  final VoidCallback onMyTasksTap;
  final VoidCallback onCustomersTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final actions = [
      _QuickActionData(
        label: 'My Leads',
        icon: Icons.assignment_ind_outlined,
        iconBg: AppColors.actionBlueBg,
        iconFg: AppColors.actionBlueFg,
        onTap: onMyLeadsTap,
      ),
      _QuickActionData(
        label: 'Make a Call',
        icon: Icons.call_outlined,
        iconBg: AppColors.actionGreenBg,
        iconFg: AppColors.actionGreenFg,
        onTap: onMakeCallTap,
      ),
      _QuickActionData(
        label: 'Follow-ups',
        icon: Icons.schedule_rounded,
        iconBg: AppColors.actionPurpleBg,
        iconFg: AppColors.actionPurpleFg,
        onTap: onFollowUpsTap,
      ),
      _QuickActionData(
        label: 'My Tasks',
        icon: Icons.checklist_rounded,
        iconBg: AppColors.actionOrangeBg,
        iconFg: AppColors.actionOrangeFg,
        onTap: onMyTasksTap,
      ),
      _QuickActionData(
        label: 'Customers',
        icon: Icons.contacts_outlined,
        iconBg: AppColors.actionBlueBg,
        iconFg: AppColors.actionBlueFg,
        onTap: onCustomersTap,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quick Actions', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 720 ? 4 : 2;
            const spacing = AppSpacing.md;
            final cardWidth =
                (constraints.maxWidth - (spacing * (columns - 1))) / columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final action in actions)
                  SizedBox(
                    width: cardWidth,
                    child: _QuickActionTile(data: action),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QuickActionData {
  const _QuickActionData({
    required this.label,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final VoidCallback onTap;
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.data});

  final _QuickActionData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      onTap: data.onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: data.iconBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(data.icon, color: data.iconFg, size: 22),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Text(
            data.label,
            style: theme.textTheme.titleMedium?.copyWith(fontSize: 14),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
