abstract final class RoutePaths {
  static const String splash = '/';

  // Auth routes
  static const String welcome = '/auth/welcome';
  static const String login = '/auth/login';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String changePassword = '/auth/change-password';

  // Employee module routes
  static const String employeeDashboard = '/employee/dashboard';
  static const String employeeLeads = '/employee/leads';
  static String employeeLeadDetail(String id) => '/employee/leads/$id';
  static const String employeeCustomers = '/employee/customers';
  static const String employeeCalls = '/employee/calls';
  static const String employeeCallHistory = '/employee/call-history';
  static const String employeeFollowUps = '/employee/follow-ups';
  static const String employeeTasks = '/employee/tasks';
  static const String employeeNotifications = '/employee/notifications';
  static const String employeeProfile = '/employee/profile';

  // Admin module routes
  static const String adminDashboard = '/admin/dashboard';
  static const String adminMore = '/admin/more';
  static const String adminEmployees = '/admin/employees';
  static const String adminLeads = '/admin/leads';
  static const String adminLeadAssignment = '/admin/lead-assignment';
  static const String adminCalls = '/admin/calls';
  static const String adminCallRecordings = '/admin/call-recordings';
  static const String adminReports = '/admin/reports';
  static const String adminReviews = '/admin/reviews';
  static const String adminFollowUpMonitoring = '/admin/follow-up-monitoring';
  static const String adminNotifications = '/admin/notifications';
}

abstract final class RouteNames {
  static const String splash = 'splash';
  static const String welcome = 'welcome';
  static const String login = 'login';
  static const String forgotPassword = 'forgotPassword';
  static const String resetPassword = 'resetPassword';
  static const String changePassword = 'changePassword';
  static const String employeeDashboard = 'employeeDashboard';
  static const String employeeLeads = 'employeeLeads';
  static const String employeeLeadDetail = 'employeeLeadDetail';
  static const String employeeCalls = 'employeeCalls';
  static const String employeeCallHistory = 'employeeCallHistory';
  static const String employeeFollowUps = 'employeeFollowUps';
  static const String employeeTasks = 'employeeTasks';
  static const String employeeNotifications = 'employeeNotifications';
  static const String employeeProfile = 'employeeProfile';
  static const String adminDashboard = 'adminDashboard';
}
