import '../../../../../core/domain/entities/user_role.dart';
import '../../domain/entities/lead_entity.dart';
import '../../domain/entities/lead_enums.dart';

String? _readNullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('Invalid string field "$key" in lead payload');
}

DateTime _readRequiredDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Missing or invalid datetime field "$key"');
  }
  return DateTime.parse(value);
}

DateTime? _readNullableDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Invalid datetime field "$key"');
  }
  return DateTime.parse(value);
}

Map<String, dynamic>? _readNullableMap(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is Map<String, dynamic>) return value;
  throw FormatException('Invalid object field "$key" in lead payload');
}

class LeadCustomerSummaryModel {
  const LeadCustomerSummaryModel({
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

  factory LeadCustomerSummaryModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final fullName = json['fullName'];
    final phone = json['phone'];

    if (id is! String || fullName is! String || phone is! String) {
      throw const FormatException('Invalid lead customer summary payload');
    }

    return LeadCustomerSummaryModel(
      id: id,
      fullName: fullName,
      companyName: _readNullableString(json, 'companyName'),
      phone: phone,
      email: _readNullableString(json, 'email'),
      city: _readNullableString(json, 'city'),
    );
  }

  LeadCustomerSummary toEntity() {
    return LeadCustomerSummary(
      id: id,
      fullName: fullName,
      companyName: companyName,
      phone: phone,
      email: email,
      city: city,
    );
  }
}

class LeadUserSummaryModel {
  const LeadUserSummaryModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;

  factory LeadUserSummaryModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final fullName = json['fullName'];
    final email = json['email'];
    final roleRaw = json['role'];

    if (id is! String ||
        fullName is! String ||
        email is! String ||
        roleRaw is! String) {
      throw const FormatException('Invalid lead user summary payload');
    }

    final role = UserRole.tryParse(roleRaw);
    if (role == null) {
      throw FormatException('Unsupported user role in lead payload: $roleRaw');
    }

    return LeadUserSummaryModel(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
    );
  }

  LeadUserSummary toEntity() {
    return LeadUserSummary(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
    );
  }
}

class LeadSummaryCountsModel {
  const LeadSummaryCountsModel({
    required this.callLogsCount,
    required this.followUpsCount,
    required this.tasksCount,
    required this.historyCount,
  });

  final int callLogsCount;
  final int followUpsCount;
  final int tasksCount;
  final int historyCount;

  factory LeadSummaryCountsModel.fromJson(Map<String, dynamic> json) {
    final callLogsCount = json['callLogsCount'];
    final followUpsCount = json['followUpsCount'];
    final tasksCount = json['tasksCount'];
    final historyCount = json['historyCount'];

    if (callLogsCount is! int ||
        followUpsCount is! int ||
        tasksCount is! int ||
        historyCount is! int) {
      throw const FormatException('Invalid lead summary counts payload');
    }

    return LeadSummaryCountsModel(
      callLogsCount: callLogsCount,
      followUpsCount: followUpsCount,
      tasksCount: tasksCount,
      historyCount: historyCount,
    );
  }

  LeadSummaryCounts toEntity() {
    return LeadSummaryCounts(
      callLogsCount: callLogsCount,
      followUpsCount: followUpsCount,
      tasksCount: tasksCount,
      historyCount: historyCount,
    );
  }
}

class LeadModel {
  const LeadModel({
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
  final LeadCustomerSummaryModel? customer;
  final LeadUserSummaryModel? assignedTo;
  final LeadUserSummaryModel? assignedBy;
  final LeadUserSummaryModel? createdBy;
  final LeadSummaryCountsModel summary;

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final fullName = json['fullName'];
    final phone = json['phone'];
    final statusRaw = json['status'];
    final priorityRaw = json['priority'];
    final summaryRaw = json['summary'];

    if (id is! String ||
        fullName is! String ||
        phone is! String ||
        statusRaw is! String ||
        priorityRaw is! String ||
        summaryRaw is! Map<String, dynamic>) {
      throw const FormatException('Invalid lead payload structure');
    }

    final customerMap = _readNullableMap(json, 'customer');
    final assignedToMap = _readNullableMap(json, 'assignedTo');
    final assignedByMap = _readNullableMap(json, 'assignedBy');
    final createdByMap = _readNullableMap(json, 'createdBy');

    return LeadModel(
      id: id,
      customerId: _readNullableString(json, 'customerId'),
      fullName: fullName,
      companyName: _readNullableString(json, 'companyName'),
      email: _readNullableString(json, 'email'),
      phone: phone,
      source: _readNullableString(json, 'source'),
      notes: _readNullableString(json, 'notes'),
      status: LeadStatus.fromApiValue(statusRaw),
      priority: LeadPriority.fromApiValue(priorityRaw),
      assignedToId: _readNullableString(json, 'assignedToId'),
      assignedById: _readNullableString(json, 'assignedById'),
      createdById: _readNullableString(json, 'createdById'),
      assignedAt: _readNullableDateTime(json, 'assignedAt'),
      lastContactedAt: _readNullableDateTime(json, 'lastContactedAt'),
      createdAt: _readRequiredDateTime(json, 'createdAt'),
      updatedAt: _readRequiredDateTime(json, 'updatedAt'),
      customer: customerMap != null
          ? LeadCustomerSummaryModel.fromJson(customerMap)
          : null,
      assignedTo: assignedToMap != null
          ? LeadUserSummaryModel.fromJson(assignedToMap)
          : null,
      assignedBy: assignedByMap != null
          ? LeadUserSummaryModel.fromJson(assignedByMap)
          : null,
      createdBy: createdByMap != null
          ? LeadUserSummaryModel.fromJson(createdByMap)
          : null,
      summary: LeadSummaryCountsModel.fromJson(summaryRaw),
    );
  }

  LeadEntity toEntity() {
    return LeadEntity(
      id: id,
      customerId: customerId,
      fullName: fullName,
      companyName: companyName,
      email: email,
      phone: phone,
      source: source,
      notes: notes,
      status: status,
      priority: priority,
      assignedToId: assignedToId,
      assignedById: assignedById,
      createdById: createdById,
      assignedAt: assignedAt,
      lastContactedAt: lastContactedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      customer: customer?.toEntity(),
      assignedTo: assignedTo?.toEntity(),
      assignedBy: assignedBy?.toEntity(),
      createdBy: createdBy?.toEntity(),
      summary: summary.toEntity(),
    );
  }
}
