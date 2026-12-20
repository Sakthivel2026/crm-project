import '../../domain/entities/lead_enums.dart';
import '../../domain/entities/lead_history_entry.dart';
import 'lead_model.dart';

String? _readNullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('Invalid string field "$key" in lead history payload');
}

LeadStatus? _readNullableStatus(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException(
      'Invalid status field "$key" in lead history payload',
    );
  }
  return LeadStatus.fromApiValue(value);
}

class LeadHistoryLeadSnapshotModel {
  const LeadHistoryLeadSnapshotModel({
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

  factory LeadHistoryLeadSnapshotModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final fullName = json['fullName'];
    final phone = json['phone'];
    final statusRaw = json['status'];
    final priorityRaw = json['priority'];

    if (id is! String ||
        fullName is! String ||
        phone is! String ||
        statusRaw is! String ||
        priorityRaw is! String) {
      throw const FormatException('Invalid lead snapshot payload in history');
    }

    return LeadHistoryLeadSnapshotModel(
      id: id,
      fullName: fullName,
      phone: phone,
      status: LeadStatus.fromApiValue(statusRaw),
      priority: LeadPriority.fromApiValue(priorityRaw),
      assignedToId: _readNullableString(json, 'assignedToId'),
    );
  }

  LeadHistoryLeadSnapshot toEntity() {
    return LeadHistoryLeadSnapshot(
      id: id,
      fullName: fullName,
      phone: phone,
      status: status,
      priority: priority,
      assignedToId: assignedToId,
    );
  }
}

class LeadHistoryEntryModel {
  const LeadHistoryEntryModel({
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
  final LeadUserSummaryModel? changedBy;
  final DateTime createdAt;

  factory LeadHistoryEntryModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final leadId = json['leadId'];
    final action = json['action'];
    final createdAtRaw = json['createdAt'];
    final changedByRaw = json['changedBy'];

    if (id is! String ||
        leadId is! String ||
        action is! String ||
        createdAtRaw is! String) {
      throw const FormatException('Invalid lead history entry payload');
    }

    if (changedByRaw != null && changedByRaw is! Map<String, dynamic>) {
      throw const FormatException('Invalid changedBy object in lead history');
    }

    return LeadHistoryEntryModel(
      id: id,
      leadId: leadId,
      changedById: _readNullableString(json, 'changedById'),
      action: action,
      previousStatus: _readNullableStatus(json, 'previousStatus'),
      newStatus: _readNullableStatus(json, 'newStatus'),
      previousAssigneeId: _readNullableString(json, 'previousAssigneeId'),
      newAssigneeId: _readNullableString(json, 'newAssigneeId'),
      note: _readNullableString(json, 'note'),
      changedBy: changedByRaw != null
          ? LeadUserSummaryModel.fromJson(changedByRaw as Map<String, dynamic>)
          : null,
      createdAt: DateTime.parse(createdAtRaw),
    );
  }

  LeadHistoryEntry toEntity() {
    return LeadHistoryEntry(
      id: id,
      leadId: leadId,
      changedById: changedById,
      action: action,
      previousStatus: previousStatus,
      newStatus: newStatus,
      previousAssigneeId: previousAssigneeId,
      newAssigneeId: newAssigneeId,
      note: note,
      changedBy: changedBy?.toEntity(),
      createdAt: createdAt,
    );
  }
}
