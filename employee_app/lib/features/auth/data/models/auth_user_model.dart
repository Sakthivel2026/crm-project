import '../../../../core/domain/entities/user_role.dart';
import '../../domain/entities/auth_user.dart';

class AuthUserModel {
  const AuthUserModel({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    required this.role,
    required this.isActive,
    this.lastLoginAt,
    required this.createdAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final UserRole role;
  final bool isActive;
  final DateTime? lastLoginAt;
  final DateTime createdAt;

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    final fullName = json['fullName'];
    final roleRaw = json['role'];
    final createdAtRaw = json['createdAt'];

    if (id is! String ||
        email is! String ||
        fullName is! String ||
        roleRaw is! String ||
        createdAtRaw is! String) {
      throw const FormatException('Invalid user payload structure');
    }

    final parsedRole = UserRole.tryParse(roleRaw);
    if (parsedRole == null) {
      throw FormatException('Unsupported user role: $roleRaw');
    }

    final lastLoginAtRaw = json['lastLoginAt'];
    final phoneRaw = json['phone'];
    final isActiveRaw = json['isActive'];

    return AuthUserModel(
      id: id,
      email: email,
      fullName: fullName,
      phone: phoneRaw is String ? phoneRaw : null,
      role: parsedRole,
      isActive: isActiveRaw is bool ? isActiveRaw : true,
      lastLoginAt: lastLoginAtRaw is String
          ? DateTime.tryParse(lastLoginAtRaw)
          : null,
      createdAt: DateTime.parse(createdAtRaw),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'fullName': fullName,
      'phone': phone,
      'role': role.apiValue,
      'isActive': isActive,
      'lastLoginAt': lastLoginAt?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  AuthUser toEntity() {
    return AuthUser(
      id: id,
      email: email,
      fullName: fullName,
      phone: phone,
      role: role,
      isActive: isActive,
      lastLoginAt: lastLoginAt,
      createdAt: createdAt,
    );
  }
}
