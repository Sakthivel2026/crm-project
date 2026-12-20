import '../../../../../core/domain/entities/user_role.dart';
import 'call_outcome.dart';

class CallEmployeeSummary {
  const CallEmployeeSummary({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;
}

class CallLogEntity {
  const CallLogEntity({
    required this.id,
    required this.employeeId,
    this.leadId,
    this.customerId,
    required this.phoneNumber,
    required this.outcome,
    required this.durationSeconds,
    this.notes,
    required this.calledAt,
    required this.createdAt,
    required this.updatedAt,
    required this.employee,
  });

  final String id;
  final String employeeId;
  final String? leadId;
  final String? customerId;
  final String phoneNumber;
  final CallOutcome outcome;
  final int durationSeconds;
  final String? notes;
  final DateTime calledAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final CallEmployeeSummary employee;
}
