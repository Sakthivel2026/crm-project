import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../domain/entities/employee_dashboard_stats.dart';

class EmployeeStatsGrid extends StatelessWidget {
  const EmployeeStatsGrid({
    super.key,
    required this.stats,
    this.onMyLeadsTap,
    this.onCallsTap,
    this.onFollowUpsTap,
    this.onTasksTap,
  });

  final EmployeeDashboardStats stats;
  final VoidCallback? onMyLeadsTap;
  final VoidCallback? onCallsTap;
  final VoidCallback? onFollowUpsTap;
  final VoidCallback? onTasksTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final items = [
      StatSummaryCard(
        value: '${stats.myLeadsCount}',
        label: 'My Leads',
        icon: Icons.people_outline_rounded,
        accentColor: AppColors.statusCalled,
        statusLabel: 'Active',
        onTap: onMyLeadsTap,
      ),
      StatSummaryCard(
        value: '${stats.callsMadeCount}',
        label: 'Calls Made',
        icon: Icons.call_made_rounded,
        accentColor: AppColors.employeeSecondary,
        statusLabel: 'Logged',
        onTap: onCallsTap,
      ),
      StatSummaryCard(
        value: '${stats.pendingFollowUpsCount}',
        label: 'Pending Follow-ups',
        icon: Icons.event_repeat_rounded,
        accentColor: AppColors.statusPending,
        statusLabel: 'Pending',
        onTap: onFollowUpsTap,
      ),
      StatSummaryCard(
        value: '${stats.completedTasksCount}',
        label: 'Completed Tasks',
        icon: Icons.task_alt_rounded,
        accentColor: AppColors.statusCompleted,
        statusLabel: 'Done',
        onTap: onTasksTap,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Overview', style: theme.textTheme.titleLarge),
            ),
          ],
        ),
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
                for (final card in items)
                  SizedBox(width: cardWidth, child: card),
              ],
            );
          },
        ),
      ],
    );
  }
}
