import 'lead_entity.dart';
import 'lead_enums.dart';

class LeadHistoryLeadSnapshot {
  const LeadHistoryLeadSnapshot({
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

class LeadHistoryEntry {
  const LeadHistoryEntry({
    required this.id,
    required this.leadId,
    this.changedById,
    required this.action,
    this.previousStatus,
    this.newStatus,
    this.previousAssigneeId,
    this.newAssigneeId,
    this.note,
    this.changedBy,
    required this.createdAt,
  });

  final String id;
  final String leadId;
  final String? changedById;
  final String action;
  final LeadStatus? previousStatus;
  final LeadStatus? newStatus;
  final String? previousAssigneeId;
  final String? newAssigneeId;
  final String? note;
  final LeadUserSummary? changedBy;
  final DateTime createdAt;
}
