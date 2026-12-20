import 'employee_dashboard_stats.dart';
import 'recent_lead_summary.dart';

class EmployeeDashboardData {
  const EmployeeDashboardData({
    required this.stats,
    required this.recentLeads,
    this.unreadNotificationsCount = 0,
  });

  final EmployeeDashboardStats stats;
  final List<RecentLeadSummary> recentLeads;
  final int unreadNotificationsCount;

  bool get isEmpty =>
      stats.myLeadsCount == 0 &&
      stats.callsMadeCount == 0 &&
      stats.pendingFollowUpsCount == 0 &&
      stats.completedTasksCount == 0 &&
      recentLeads.isEmpty;
}
