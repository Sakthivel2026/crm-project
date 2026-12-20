import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../auth/presentation/providers/auth_session_provider.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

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
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Refresh Profile',
            onPressed: session.isLoading
                ? null
                : () => ref.read(authSessionProvider.notifier).refreshProfile(),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: session.isLoading
                ? null
                : () => ref.read(authSessionProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: colorScheme.primaryContainer,
                          child: Icon(
                            Icons.admin_panel_settings_outlined,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.fullName ?? 'Administrator',
                                style: theme.textTheme.titleLarge,
                              ),
                              Text(
                                user?.email ?? '',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        Chip(label: Text(user?.role.displayName ?? 'Admin')),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Monitor your CRM and manage the team from one place.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Management', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            _AdminDashboardTile(
              icon: Icons.analytics_outlined,
              title: 'Reports & Analytics',
              subtitle: 'Live totals for employees, leads, calls and reviews',
              onTap: () => context.push(RoutePaths.adminReports),
            ),
            _AdminDashboardTile(
              icon: Icons.mic_none_rounded,
              title: 'Call Recordings',
              subtitle: 'Browse recordings attached to calls',
              onTap: () => context.push(RoutePaths.adminCallRecordings),
            ),
            _AdminDashboardTile(
              icon: Icons.star_outline_rounded,
              title: 'Reviews & Feedback',
              subtitle: 'Review employee ratings and comments',
              onTap: () => context.push(RoutePaths.adminReviews),
            ),
            _AdminDashboardTile(
              icon: Icons.event_repeat_rounded,
              title: 'Follow-up Monitoring',
              subtitle: 'Track scheduled customer follow-ups',
              onTap: () => context.push(RoutePaths.adminFollowUpMonitoring),
            ),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.lock_reset_outlined),
                    title: const Text('Change Password'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(RoutePaths.changePassword),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Logout'),
                    onTap: session.isLoading
                        ? null
                        : () => ref.read(authSessionProvider.notifier).logout(),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.devices_other_outlined),
                    title: const Text('Logout All Devices'),
                    onTap: session.isLoading
                        ? null
                        : () => _confirmLogoutAll(context, ref),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminDashboardTile extends StatelessWidget {
  const _AdminDashboardTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
