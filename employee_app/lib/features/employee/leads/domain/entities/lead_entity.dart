import '../../../../../core/domain/entities/user_role.dart';
import 'lead_enums.dart';

class LeadCustomerSummary {
  const LeadCustomerSummary({
    required this.id,
    required this.fullName,
    this.companyName,
    required this.phone,
    this.email,
    this.city,
  });

  final String id;
  final String fullName;
  final String? companyName;
  final String phone;
  final String? email;
  final String? city;
}

class LeadUserSummary {
  const LeadUserSummary({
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

class LeadSummaryCounts {
  const LeadSummaryCounts({
    required this.callLogsCount,
    required this.followUpsCount,
    required this.tasksCount,
    required this.historyCount,
  });

  final int callLogsCount;
  final int followUpsCount;
  final int tasksCount;
  final int historyCount;
}

class LeadEntity {
  const LeadEntity({
    required this.id,
    this.customerId,
    required this.fullName,
    this.companyName,
    this.email,
    required this.phone,
    this.source,
    this.notes,
    required this.status,
    required this.priority,
    this.assignedToId,
    this.assignedById,
    this.createdById,
    this.assignedAt,
    this.lastContactedAt,
    required this.createdAt,
    required this.updatedAt,
    this.customer,
    this.assignedTo,
    this.assignedBy,
    this.createdBy,
    required this.summary,
  });

  final String id;
  final String? customerId;
  final String fullName;
  final String? companyName;
  final String? email;
  final String phone;
  final String? source;
  final String? notes;
  final LeadStatus status;
  final LeadPriority priority;
  final String? assignedToId;
  final String? assignedById;
  final String? createdById;
  final DateTime? assignedAt;
  final DateTime? lastContactedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final LeadCustomerSummary? customer;
  final LeadUserSummary? assignedTo;
  final LeadUserSummary? assignedBy;
  final LeadUserSummary? createdBy;
  final LeadSummaryCounts summary;
}
