import '../entities/employee_dashboard_data.dart';
import '../repositories/employee_dashboard_repository.dart';

class GetEmployeeDashboardUseCase {
  const GetEmployeeDashboardUseCase(this._repository);

  final EmployeeDashboardRepository _repository;

  Future<EmployeeDashboardData> call() {
    return _repository.getDashboardOverview();
  }
}
