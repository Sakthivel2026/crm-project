import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../auth/presentation/providers/auth_session_provider.dart';
import '../../../dashboard/presentation/widgets/admin_side_drawer.dart';

class AdminMoreScreen extends ConsumerWidget {
  const AdminMoreScreen({super.key});

  Future<void> _confirmLogoutAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout All Devices'),
        content: const Text(
          'This will revoke all active admin sessions across devices. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Logout All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authSessionProvider.notifier).logoutAll();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final user = session.user;
    final theme = Theme.of(context);

    const destinations = <_ManagementDestination>[
      _ManagementDestination(
        key: Key('admin-more-calls'),
        title: 'Call Activity',
        subtitle: 'Browse employee call logs',
        icon: Icons.call_rounded,
        route: RoutePaths.adminCalls,
        iconBackground: Color(0xFF547387),
      ),
      _ManagementDestination(
        key: Key('admin-more-recordings'),
        title: 'Call Recordings',
        subtitle: 'Review recordings attached to calls',
        icon: Icons.mic_rounded,
        route: RoutePaths.adminCallRecordings,
        iconBackground: Color(0xFFDC2626),
      ),
      _ManagementDestination(
        key: Key('admin-more-reports'),
        title: 'Reports & Analytics',
        subtitle: 'Company-wide CRM activity',
        icon: Icons.analytics_outlined,
        route: RoutePaths.adminReports,
        iconBackground: Color(0xFFEA580C),
      ),
      _ManagementDestination(
        key: Key('admin-more-reviews'),
        title: 'Reviews & Feedback',
        subtitle: 'Employee ratings and comments',
        icon: Icons.star_rounded,
        route: RoutePaths.adminReviews,
        iconBackground: Color(0xFF2563EB),
      ),
      _ManagementDestination(
        key: Key('admin-more-follow-ups'),
        title: 'Follow-up Monitoring',
        subtitle: 'Track scheduled customer follow-ups',
        icon: Icons.event_repeat_rounded,
        route: RoutePaths.adminFollowUpMonitoring,
        iconBackground: Color(0xFF5B4BDB),
      ),
      _ManagementDestination(
        key: Key('admin-more-lead-assignment'),
        title: 'Lead Assignment',
        subtitle: 'Assign leads to active employees',
        icon: Icons.assignment_ind_rounded,
        route: RoutePaths.adminLeadAssignment,
        iconBackground: Color(0xFF0F9D58),
        cardBackground: Color(0xFFDCF5E7),
        cardBorderColor: Color(0xFFB7E4CA),
      ),
    ];

    return Scaffold(
      drawer: AdminSideDrawer(
        onConfirmLogoutAll: () => _confirmLogoutAll(context, ref),
      ),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163278),
        foregroundColor: AppColors.white,
        title: const Text('CRM Management'),
        actions: [
          IconButton(
            key: const Key('admin-more-notifications-button'),
            tooltip: 'Notifications',
            onPressed: () => context.push(RoutePaths.adminNotifications),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            key: const Key('admin-more-refresh-button'),
            tooltip: 'Refresh Profile',
            onPressed: session.isLoading
                ? null
                : () => ref.read(authSessionProvider.notifier).refreshProfile(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(authSessionProvider.notifier).refreshProfile(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Management',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: AppColors.slate900,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (user != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs + 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.adminPrimaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.admin_panel_settings_outlined,
                            size: 14,
                            color: Color(0xFF163278),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            user.fullName,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: const Color(0xFF163278),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              for (var i = 0; i < destinations.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                _ManagementCard(
                  destination: destinations[i],
                  onTap: () => context.push(destinations[i].route),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ManagementDestination {
  const _ManagementDestination({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.iconBackground,
    this.cardBackground = AppColors.white,
    this.cardBorderColor = AppColors.slate200,
  });

  final Key key;
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final Color iconBackground;
  final Color cardBackground;
  final Color cardBorderColor;
}

class _ManagementCard extends StatelessWidget {
  const _ManagementCard({required this.destination, required this.onTap});

  final _ManagementDestination destination;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: destination.key,
      decoration: BoxDecoration(
        color: destination.cardBackground,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: destination.cardBorderColor),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md + 2,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: destination.iconBackground,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    destination.icon,
                    color: AppColors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        destination.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.slate900,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        destination.subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.slate600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.slate400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
