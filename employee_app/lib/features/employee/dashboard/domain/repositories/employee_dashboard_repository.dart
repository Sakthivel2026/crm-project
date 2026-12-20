import '../entities/employee_dashboard_data.dart';

abstract interface class EmployeeDashboardRepository {
  Future<EmployeeDashboardData> getDashboardOverview();
}
