enum UserRole {
  employee,
  admin;

  String get apiValue {
    switch (this) {
      case UserRole.employee:
        return 'EMPLOYEE';
      case UserRole.admin:
        return 'ADMIN';
    }
  }

  String get displayName {
    switch (this) {
      case UserRole.employee:
        return 'Employee';
      case UserRole.admin:
        return 'Admin';
    }
  }

  static UserRole? tryParse(String? value) {
    if (value == null) return null;
    switch (value.trim().toUpperCase()) {
      case 'EMPLOYEE':
        return UserRole.employee;
      case 'ADMIN':
        return UserRole.admin;
      default:
        return null;
    }
  }
}
