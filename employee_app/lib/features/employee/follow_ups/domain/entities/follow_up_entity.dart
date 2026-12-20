import '../../../../../core/domain/entities/user_role.dart';
import '../../../calls/domain/entities/call_outcome.dart';
import '../../../leads/domain/entities/lead_enums.dart';
import 'follow_up_status.dart';

class FollowUpEmployeeSummary {
  const FollowUpEmployeeSummary({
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

class FollowUpLeadSummary {
  const FollowUpLeadSummary({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.status,
    required this.priority,
    this.assignedToId,
  });

  final String id;
  final String fullName;
  final String phone;
  final LeadStatus status;
  final LeadPriority priority;
  final String? assignedToId;
}

class FollowUpCustomerSummary {
  const FollowUpCustomerSummary({
    required this.id,
    required this.fullName,
    this.companyName,
    required this.phone,
  });

  final String id;
  final String fullName;
  final String? companyName;
  final String phone;
}

class FollowUpCallLogSummary {
  const FollowUpCallLogSummary({
    required this.id,
    required this.outcome,
    required this.calledAt,
  });

  final String id;
  final CallOutcome outcome;
  final DateTime calledAt;
}

class FollowUpEntity {
  const FollowUpEntity({
    required this.id,
    required this.leadId,
    this.customerId,
    required this.employeeId,
    this.callLogId,
    required this.scheduledAt,
    required this.status,
    this.notes,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.employee,
    required this.lead,
    this.customer,
    this.callLog,
  });

  final String id;
  final String leadId;
  final String? customerId;
  final String employeeId;
  final String? callLogId;
  final DateTime scheduledAt;
  final FollowUpStatus status;
  final String? notes;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final FollowUpEmployeeSummary employee;
  final FollowUpLeadSummary lead;
  final FollowUpCustomerSummary? customer;
  final FollowUpCallLogSummary? callLog;

  /// Matches backend overdue semantics: PENDING with scheduledAt strictly before now.
  bool isOverdueAt(DateTime now) =>
      status == FollowUpStatus.pending &&
      scheduledAt.toUtc().isBefore(now.toUtc());

  bool get isOverdue => isOverdueAt(DateTime.now());

  bool isUpcomingAt(DateTime now) =>
      status == FollowUpStatus.pending &&
      !scheduledAt.toUtc().isBefore(now.toUtc());

  bool get isUpcoming => isUpcomingAt(DateTime.now());

  bool isDueSoonAt(
    DateTime now, {
    Duration window = const Duration(hours: 24),
  }) {
    if (!isUpcomingAt(now)) {
      return false;
    }
    return scheduledAt.toUtc().difference(now.toUtc()) <= window;
  }
}
