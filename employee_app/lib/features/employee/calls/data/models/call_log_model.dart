import '../../../../../core/domain/entities/user_role.dart';
import '../../domain/entities/call_log_entity.dart';
import '../../domain/entities/call_outcome.dart';

String? _readNullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('Invalid string field "$key" in call log payload');
}

DateTime _readRequiredDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Missing or invalid datetime field "$key"');
  }
  return DateTime.parse(value);
}

class CallEmployeeSummaryModel {
  const CallEmployeeSummaryModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;

  factory CallEmployeeSummaryModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final fullName = json['fullName'];
    final email = json['email'];
    final roleRaw = json['role'];

    if (id is! String ||
        fullName is! String ||
        email is! String ||
        roleRaw is! String) {
      throw const FormatException('Invalid employee summary in call payload');
    }

    final role = UserRole.tryParse(roleRaw);
    if (role == null) {
      throw FormatException('Unsupported user role in call payload: $roleRaw');
    }

    return CallEmployeeSummaryModel(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
    );
  }

  CallEmployeeSummary toEntity() {
    return CallEmployeeSummary(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
    );
  }
}

class CallLogModel {
  const CallLogModel({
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
  final CallEmployeeSummaryModel employee;

  factory CallLogModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final employeeId = json['employeeId'];
    final phoneNumber = json['phoneNumber'];
    final outcomeRaw = json['outcome'];
    final durationSeconds = json['durationSeconds'];
    final employeeRaw = json['employee'];

    if (id is! String ||
        employeeId is! String ||
        phoneNumber is! String ||
        outcomeRaw is! String ||
        durationSeconds is! int ||
        employeeRaw is! Map<String, dynamic>) {
      throw const FormatException('Invalid call log payload structure');
    }

    return CallLogModel(
      id: id,
      employeeId: employeeId,
      leadId: _readNullableString(json, 'leadId'),
      customerId: _readNullableString(json, 'customerId'),
      phoneNumber: phoneNumber,
      outcome: CallOutcome.fromApiValue(outcomeRaw),
      durationSeconds: durationSeconds,
      notes: _readNullableString(json, 'notes'),
      calledAt: _readRequiredDateTime(json, 'calledAt'),
      createdAt: _readRequiredDateTime(json, 'createdAt'),
      updatedAt: _readRequiredDateTime(json, 'updatedAt'),
      employee: CallEmployeeSummaryModel.fromJson(employeeRaw),
    );
  }

  CallLogEntity toEntity() {
    return CallLogEntity(
      id: id,
      employeeId: employeeId,
      leadId: leadId,
      customerId: customerId,
      phoneNumber: phoneNumber,
      outcome: outcome,
      durationSeconds: durationSeconds,
      notes: notes,
      calledAt: calledAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      employee: employee.toEntity(),
    );
  }
}
