import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../../../auth/presentation/providers/auth_session_provider.dart';
import '../providers/employee_dashboard_provider.dart';
import '../widgets/employee_dashboard_header.dart';
import '../widgets/employee_quick_actions.dart';
import '../widgets/employee_stats_grid.dart';
import '../widgets/recent_leads_section.dart';

class EmployeeDashboardScreen extends ConsumerStatefulWidget {
  const EmployeeDashboardScreen({super.key});

  @override
  ConsumerState<EmployeeDashboardScreen> createState() =>
      _EmployeeDashboardScreenState();
}

class _EmployeeDashboardScreenState
    extends ConsumerState<EmployeeDashboardScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final state = ref.read(employeeDashboardProvider);
      if (state.status == EmployeeDashboardStatus.initial) {
        ref.read(employeeDashboardProvider.notifier).loadDashboard();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final dashboardState = ref.watch(employeeDashboardProvider);
    final user = session.user;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.read(employeeDashboardProvider.notifier).refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: EmployeeDashboardHeader(
                user: user,
                unreadNotificationsCount:
                    dashboardState.data?.unreadNotificationsCount ?? 0,
                onNotificationsTap: () =>
                    context.push(RoutePaths.employeeNotifications),
                onProfileTap: () => context.go(RoutePaths.employeeProfile),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              sliver: SliverToBoxAdapter(
                child: _buildBody(context, dashboardState),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    EmployeeDashboardState dashboardState,
  ) {
    switch (dashboardState.status) {
      case EmployeeDashboardStatus.initial:
      case EmployeeDashboardStatus.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
          child: AppLoadingView(message: 'Loading your dashboard...'),
        );
      case EmployeeDashboardStatus.error:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
          child: AppErrorView(
            title: 'Dashboard Unavailable',
            message:
                dashboardState.errorMessage ?? 'Unable to load dashboard data.',
            onRetry: () =>
                ref.read(employeeDashboardProvider.notifier).loadDashboard(),
          ),
        );
      case EmployeeDashboardStatus.empty:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EmployeeQuickActions(
              onMyLeadsTap: () => context.go(RoutePaths.employeeLeads),
              onMakeCallTap: () => context.go(RoutePaths.employeeCalls),
              onFollowUpsTap: () => context.push(RoutePaths.employeeFollowUps),
              onMyTasksTap: () => context.push(RoutePaths.employeeTasks),
              onCustomersTap: () => context.push(RoutePaths.employeeCustomers),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              child: AppEmptyView(
                icon: Icons.analytics_outlined,
                title: 'No dashboard activity yet',
                subtitle: 'Your assigned leads, calls, follow-ups, and tasks will appear here.',
                actionLabel: 'Refresh',
                onAction: () => ref
                    .read(employeeDashboardProvider.notifier)
                    .loadDashboard(),
              ),
            ),
          ],
        );
      case EmployeeDashboardStatus.loaded:
        final data = dashboardState.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EmployeeStatsGrid(
              stats: data.stats,
              onMyLeadsTap: () => context.go(RoutePaths.employeeLeads),
              onCallsTap: () => context.go(RoutePaths.employeeCalls),
              onFollowUpsTap: () => context.push(RoutePaths.employeeFollowUps),
              onTasksTap: () => context.push(RoutePaths.employeeTasks),
            ),
            const SizedBox(height: AppSpacing.xxl),
            EmployeeQuickActions(
              onMyLeadsTap: () => context.go(RoutePaths.employeeLeads),
              onMakeCallTap: () => context.go(RoutePaths.employeeCalls),
              onFollowUpsTap: () => context.push(RoutePaths.employeeFollowUps),
              onMyTasksTap: () => context.push(RoutePaths.employeeTasks),
              onCustomersTap: () => context.push(RoutePaths.employeeCustomers),
            ),
            const SizedBox(height: AppSpacing.xxl),
            RecentLeadsSection(
              leads: data.recentLeads,
              onViewAllTap: () => context.go(RoutePaths.employeeLeads),
              onLeadTap: (lead) =>
                  context.push(RoutePaths.employeeLeadDetail(lead.id)),
            ),
          ],
        );
    }
  }
}
