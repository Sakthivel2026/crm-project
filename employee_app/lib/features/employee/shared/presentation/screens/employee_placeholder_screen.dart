import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';

/// Temporary Phase 3 placeholder screen for Employee functional modules
/// scheduled for Phase 4 (Leads, Calls, Follow-ups, Tasks, Notifications).
class EmployeePlaceholderScreen extends StatelessWidget {
  const EmployeePlaceholderScreen({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    this.showBackToHome = true,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool showBackToHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.softBlueSurface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: Icon(
                        icon,
                        size: 32,
                        color: AppColors.employeePrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      title,
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      description,
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const CrmStatusBadge(
                      status: CrmStatusType.followUp,
                      label: 'Scheduled for Phase 4',
                    ),
                    if (showBackToHome) ...[
                      const SizedBox(height: AppSpacing.xl),
                      AppSecondaryButton(
                        label: 'Back to Dashboard',
                        icon: Icons.home_outlined,
                        onPressed: () =>
                            context.go(RoutePaths.employeeDashboard),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
