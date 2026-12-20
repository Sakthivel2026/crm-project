class EmployeeDashboardStats {
  const EmployeeDashboardStats({
    required this.myLeadsCount,
    required this.callsMadeCount,
    required this.pendingFollowUpsCount,
    required this.completedTasksCount,
  });

  final int myLeadsCount;
  final int callsMadeCount;
  final int pendingFollowUpsCount;
  final int completedTasksCount;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EmployeeDashboardStats &&
        other.myLeadsCount == myLeadsCount &&
        other.callsMadeCount == callsMadeCount &&
        other.pendingFollowUpsCount == pendingFollowUpsCount &&
        other.completedTasksCount == completedTasksCount;
  }

  @override
  int get hashCode => Object.hash(
    myLeadsCount,
    callsMadeCount,
    pendingFollowUpsCount,
    completedTasksCount,
  );
}
