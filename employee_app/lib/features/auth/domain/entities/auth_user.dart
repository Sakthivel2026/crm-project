import '../../../../core/domain/entities/user_role.dart';

class AuthUser {
  const AuthUser({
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

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthUser &&
        other.id == id &&
        other.email == email &&
        other.fullName == fullName &&
        other.phone == phone &&
        other.role == role &&
        other.isActive == isActive &&
        other.lastLoginAt == lastLoginAt &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    email,
    fullName,
    phone,
    role,
    isActive,
    lastLoginAt,
    createdAt,
  );
}
