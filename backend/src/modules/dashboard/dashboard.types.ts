export interface DashboardStatistics {
  myLeadsCount: number;
  callsMadeCount: number;
  pendingFollowUpsCount: number;
  completedTasksCount: number;
  unreadNotificationsCount: number;
}

export interface DashboardResult {
  statistics: DashboardStatistics;
}
