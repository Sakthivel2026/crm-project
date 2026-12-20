import '../../../../../core/domain/entities/user_role.dart';
import '../../../calls/domain/entities/call_outcome.dart';
import '../../../leads/domain/entities/lead_enums.dart';
import '../../domain/entities/follow_up_entity.dart';
import '../../domain/entities/follow_up_status.dart';

class FollowUpEmployeeSummaryModel {
  const FollowUpEmployeeSummaryModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;

  factory FollowUpEmployeeSummaryModel.fromJson(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final fullName = _requireString(json, 'fullName');
    final email = _requireString(json, 'email');
    final roleRaw = _requireString(json, 'role');
    final role = UserRole.tryParse(roleRaw);
    if (role == null) {
      throw FormatException('Unsupported employee role in follow-up: $roleRaw');
    }
    return FollowUpEmployeeSummaryModel(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
    );
  }

  FollowUpEmployeeSummary toEntity() {
    return FollowUpEmployeeSummary(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
    );
  }
}

class FollowUpLeadSummaryModel {
  const FollowUpLeadSummaryModel({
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

  factory FollowUpLeadSummaryModel.fromJson(Map<String, dynamic> json) {
    return FollowUpLeadSummaryModel(
      id: _requireString(json, 'id'),
      fullName: _requireString(json, 'fullName'),
      phone: _requireString(json, 'phone'),
      status: LeadStatus.fromApiValue(_requireString(json, 'status')),
      priority: LeadPriority.fromApiValue(_requireString(json, 'priority')),
      assignedToId: _optionalString(json, 'assignedToId'),
    );
  }

  FollowUpLeadSummary toEntity() {
    return FollowUpLeadSummary(
      id: id,
      fullName: fullName,
      phone: phone,
      status: status,
      priority: priority,
      assignedToId: assignedToId,
    );
  }
}

class FollowUpCustomerSummaryModel {
  const FollowUpCustomerSummaryModel({
    required this.id,
    required this.fullName,
    this.companyName,
    required this.phone,
  });

  final String id;
  final String fullName;
  final String? companyName;
  final String phone;

  factory FollowUpCustomerSummaryModel.fromJson(Map<String, dynamic> json) {
    return FollowUpCustomerSummaryModel(
      id: _requireString(json, 'id'),
      fullName: _requireString(json, 'fullName'),
      companyName: _optionalString(json, 'companyName'),
      phone: _requireString(json, 'phone'),
    );
  }

  FollowUpCustomerSummary toEntity() {
    return FollowUpCustomerSummary(
      id: id,
      fullName: fullName,
      companyName: companyName,
      phone: phone,
    );
  }
}

class FollowUpCallLogSummaryModel {
  const FollowUpCallLogSummaryModel({
    required this.id,
    required this.outcome,
    required this.calledAt,
  });

  final String id;
  final CallOutcome outcome;
  final DateTime calledAt;

  factory FollowUpCallLogSummaryModel.fromJson(Map<String, dynamic> json) {
    return FollowUpCallLogSummaryModel(
      id: _requireString(json, 'id'),
      outcome: CallOutcome.fromApiValue(_requireString(json, 'outcome')),
      calledAt: _requireDateTime(json, 'calledAt'),
    );
  }

  FollowUpCallLogSummary toEntity() {
    return FollowUpCallLogSummary(id: id, outcome: outcome, calledAt: calledAt);
  }
}

class FollowUpModel {
  const FollowUpModel({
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
  final FollowUpEmployeeSummaryModel employee;
  final FollowUpLeadSummaryModel lead;
  final FollowUpCustomerSummaryModel? customer;
  final FollowUpCallLogSummaryModel? callLog;

  factory FollowUpModel.fromJson(Map<String, dynamic> json) {
    final employeeRaw = json['employee'];
    if (employeeRaw is! Map<String, dynamic>) {
      throw const FormatException(
        'Missing employee summary in follow-up payload',
      );
    }

    final leadRaw = json['lead'];
    if (leadRaw is! Map<String, dynamic>) {
      throw const FormatException('Missing lead summary in follow-up payload');
    }

    final customerRaw = json['customer'];
    final callLogRaw = json['callLog'];

    return FollowUpModel(
      id: _requireString(json, 'id'),
      leadId: _requireString(json, 'leadId'),
      customerId: _optionalString(json, 'customerId'),
      employeeId: _requireString(json, 'employeeId'),
      callLogId: _optionalString(json, 'callLogId'),
      scheduledAt: _requireDateTime(json, 'scheduledAt'),
      status: FollowUpStatus.fromApiValue(_requireString(json, 'status')),
      notes: _optionalString(json, 'notes'),
      completedAt: _optionalDateTime(json, 'completedAt'),
      createdAt: _requireDateTime(json, 'createdAt'),
      updatedAt: _requireDateTime(json, 'updatedAt'),
      employee: FollowUpEmployeeSummaryModel.fromJson(employeeRaw),
      lead: FollowUpLeadSummaryModel.fromJson(leadRaw),
      customer: customerRaw is Map<String, dynamic>
          ? FollowUpCustomerSummaryModel.fromJson(customerRaw)
          : null,
      callLog: callLogRaw is Map<String, dynamic>
          ? FollowUpCallLogSummaryModel.fromJson(callLogRaw)
          : null,
    );
  }

  FollowUpEntity toEntity() {
    return FollowUpEntity(
      id: id,
      leadId: leadId,
      customerId: customerId,
      employeeId: employeeId,
      callLogId: callLogId,
      scheduledAt: scheduledAt,
      status: status,
      notes: notes,
      completedAt: completedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      employee: employee.toEntity(),
      lead: lead.toEntity(),
      customer: customer?.toEntity(),
      callLog: callLog?.toEntity(),
    );
  }
}

String _requireString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing or invalid $key in follow-up payload');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Invalid $key in follow-up payload');
  }
  return value;
}

DateTime _requireDateTime(Map<String, dynamic> json, String key) {
  final raw = _requireString(json, key);
  return DateTime.parse(raw);
}

DateTime? _optionalDateTime(Map<String, dynamic> json, String key) {
  final raw = _optionalString(json, key);
  if (raw == null || raw.trim().isEmpty) return null;
  return DateTime.parse(raw);
}
