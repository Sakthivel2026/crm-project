import 'package:flutter/material.dart';

import '../domain/entities/user_role.dart';
import 'admin_theme.dart';
import 'employee_theme.dart';

abstract final class AppTheme {
  static ThemeData forRole(UserRole? role) {
    switch (role) {
      case UserRole.admin:
        return AdminTheme.light;
      case UserRole.employee:
      case null:
        return EmployeeTheme.light;
    }
  }
}
