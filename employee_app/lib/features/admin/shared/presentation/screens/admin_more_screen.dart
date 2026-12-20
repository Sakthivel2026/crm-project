import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';

class AdminMoreScreen extends StatelessWidget {
  const AdminMoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destinations =
        <({String title, String subtitle, IconData icon, String route})>[
          (
            title: 'Call Activity',
            subtitle: 'Browse employee call logs',
            icon: Icons.call_outlined,
            route: RoutePaths.adminCalls,
          ),
          (
            title: 'Call Recordings',
            subtitle: 'Review recordings attached to calls',
            icon: Icons.mic_none_rounded,
            route: RoutePaths.adminCallRecordings,
          ),
          (
            title: 'Reports & Analytics',
            subtitle: 'Company-wide CRM activity',
            icon: Icons.analytics_outlined,
            route: RoutePaths.adminReports,
          ),
          (
            title: 'Reviews & Feedback',
            subtitle: 'Employee ratings and comments',
            icon: Icons.star_outline_rounded,
            route: RoutePaths.adminReviews,
          ),
          (
            title: 'Follow-up Monitoring',
            subtitle: 'Track scheduled customer follow-ups',
            icon: Icons.event_repeat_rounded,
            route: RoutePaths.adminFollowUpMonitoring,
          ),
          (
            title: 'Lead Assignment',
            subtitle: 'Assign leads to active employees',
            icon: Icons.assignment_ind_outlined,
            route: RoutePaths.adminLeadAssignment,
          ),
        ];

    return Scaffold(
      appBar: AppBar(title: const Text('CRM Management')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text('More tools', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          for (final destination in destinations)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.adminPrimaryContainer,
                  foregroundColor: AppColors.adminPrimary,
                  child: Icon(destination.icon),
                ),
                title: Text(destination.title),
                subtitle: Text(destination.subtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(destination.route),
              ),
            ),
        ],
      ),
    );
  }
}
