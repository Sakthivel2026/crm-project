import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/employee_dashboard_data.dart';
import '../../domain/repositories/employee_dashboard_repository.dart';
import '../datasources/employee_dashboard_remote_datasource.dart';

final employeeDashboardRepositoryProvider =
    Provider<EmployeeDashboardRepository>((ref) {
      return EmployeeDashboardRepositoryImpl(
        ref.watch(employeeDashboardRemoteDataSourceProvider),
      );
    });

class EmployeeDashboardRepositoryImpl implements EmployeeDashboardRepository {
  const EmployeeDashboardRepositoryImpl(this._remoteDataSource);

  final EmployeeDashboardRemoteDataSource _remoteDataSource;

  @override
  Future<EmployeeDashboardData> getDashboardOverview() {
    return _remoteDataSource.fetchDashboard();
  }
}
