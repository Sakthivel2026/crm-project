import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/error/app_exception.dart';
import '../../data/repositories/employee_dashboard_repository_impl.dart';
import '../../domain/entities/employee_dashboard_data.dart';
import '../../domain/entities/employee_dashboard_stats.dart';
import '../../domain/entities/recent_lead_summary.dart';
import '../../domain/usecases/get_employee_dashboard_usecase.dart';

enum EmployeeDashboardStatus { initial, loading, loaded, empty, error }

class EmployeeDashboardState {
  const EmployeeDashboardState({
    this.status = EmployeeDashboardStatus.initial,
    this.data,
    this.isRefreshing = false,
    this.errorMessage,
  });

  final EmployeeDashboardStatus status;
  final EmployeeDashboardData? data;
  final bool isRefreshing;
  final String? errorMessage;

  EmployeeDashboardStats? get stats => data?.stats;
  List<RecentLeadSummary> get recentLeads => data?.recentLeads ?? const [];

  EmployeeDashboardState copyWith({
    EmployeeDashboardStatus? status,
    EmployeeDashboardData? data,
    bool clearData = false,
    bool? isRefreshing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EmployeeDashboardState(
      status: status ?? this.status,
      data: clearData ? null : (data ?? this.data),
      isRefreshing: isRefreshing ?? this.isRefreshing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final getEmployeeDashboardUseCaseProvider =
    Provider<GetEmployeeDashboardUseCase>((ref) {
      return GetEmployeeDashboardUseCase(
        ref.watch(employeeDashboardRepositoryProvider),
      );
    });

class EmployeeDashboardNotifier extends Notifier<EmployeeDashboardState> {
  GetEmployeeDashboardUseCase get _getDashboard =>
      ref.read(getEmployeeDashboardUseCaseProvider);

  @override
  EmployeeDashboardState build() => const EmployeeDashboardState();

  Future<void> loadDashboard() async {
    state = state.copyWith(
      status: EmployeeDashboardStatus.loading,
      clearError: true,
    );

    try {
      final result = await _getDashboard();
      if (!ref.mounted) return;

      if (result.isEmpty) {
        state = EmployeeDashboardState(
          status: EmployeeDashboardStatus.empty,
          data: result,
        );
        return;
      }

      state = EmployeeDashboardState(
        status: EmployeeDashboardStatus.loaded,
        data: result,
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        status: EmployeeDashboardStatus.error,
        errorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        status: EmployeeDashboardStatus.error,
        errorMessage: 'Unable to load dashboard overview. Please try again.',
      );
    }
  }

  Future<void> refresh() async {
    if (state.isRefreshing) return;

    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final result = await _getDashboard();
      if (!ref.mounted) return;

      state = EmployeeDashboardState(
        status: result.isEmpty
            ? EmployeeDashboardStatus.empty
            : EmployeeDashboardStatus.loaded,
        data: result,
        isRefreshing: false,
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        status: EmployeeDashboardStatus.error,
        isRefreshing: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        status: EmployeeDashboardStatus.error,
        isRefreshing: false,
        errorMessage: 'Unable to refresh dashboard overview.',
      );
    }
  }
}

final employeeDashboardProvider =
    NotifierProvider<EmployeeDashboardNotifier, EmployeeDashboardState>(
      EmployeeDashboardNotifier.new,
    );
