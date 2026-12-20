abstract final class ApiEndpoints {
  static const String health = '/health';

  // Authentication endpoints (Stage 2 backend contract)
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String logoutAll = '/auth/logout-all';
  static const String me = '/auth/me';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String changePassword = '/auth/change-password';

  // Dashboard endpoints
  static const String dashboard = '/dashboard';

  // Leads endpoints (Stage C backend contract)
  static const String leads = '/leads';
  static String leadById(String id) => '/leads/$id';
  static String leadHistory(String id) => '/leads/$id/history';

  // Calls endpoints (Stage D backend contract)
  static const String calls = '/calls';

  // Follow-ups endpoints (Stage E backend contract)
  static const String followUps = '/follow-ups';
  static String followUpById(String id) => '/follow-ups/$id';
  static String followUpStatus(String id) => '/follow-ups/$id/status';
}
