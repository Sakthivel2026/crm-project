enum AppEnvironment {
  development,
  staging,
  production;

  static AppEnvironment fromString(String value) {
    switch (value.toLowerCase()) {
      case 'staging':
        return AppEnvironment.staging;
      case 'production':
        return AppEnvironment.production;
      case 'development':
      default:
        return AppEnvironment.development;
    }
  }
}

class EnvConfig {
  const EnvConfig._({
    required this.environment,
    required this.apiBaseUrl,
    required this.socketUrl,
    required this.enableNetworkLogs,
  });

  final AppEnvironment environment;
  final String apiBaseUrl;
  final String socketUrl;
  final bool enableNetworkLogs;

  static const String _rawEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );

  // Default 10.0.2.2 targets host localhost from an Android Emulator.
  // For a physical Android device on the same Wi-Fi, pass:
  // --dart-define=API_HOST=<WINDOWS_PC_LAN_IPV4>
  static const String _rawApiHost = String.fromEnvironment(
    'API_HOST',
    defaultValue: '10.0.2.2',
  );

  static const String _rawApiPort = String.fromEnvironment(
    'API_PORT',
    defaultValue: '4000',
  );

  // Explicit overrides take precedence (recommended for staging/production HTTPS).
  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const String _rawSocketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: '',
  );

  static const bool _rawEnableLogs = bool.fromEnvironment(
    'ENABLE_NETWORK_LOGS',
    defaultValue: true,
  );

  static EnvConfig load() => resolve();

  static EnvConfig resolve({
    String appEnv = _rawEnv,
    String apiHost = _rawApiHost,
    String apiPort = _rawApiPort,
    String apiBaseUrl = _rawApiBaseUrl,
    String socketUrl = _rawSocketUrl,
    bool enableNetworkLogs = _rawEnableLogs,
  }) {
    final env = AppEnvironment.fromString(appEnv);
    final normalizedHost = apiHost.trim().isEmpty ? '10.0.2.2' : apiHost.trim();
    final normalizedPort = apiPort.trim().isEmpty ? '4000' : apiPort.trim();

    final resolvedApiBaseUrl = apiBaseUrl.trim().isNotEmpty
        ? apiBaseUrl.trim()
        : env == AppEnvironment.production
        ? 'https://crm-project-8256.onrender.com/api/v1'
        : 'http://$normalizedHost:$normalizedPort/api/v1';

    final resolvedSocketUrl = socketUrl.trim().isNotEmpty
        ? socketUrl.trim()
        : env == AppEnvironment.production
        ? 'https://crm-project-8256.onrender.com'
        : 'http://$normalizedHost:$normalizedPort';

    return EnvConfig._(
      environment: env,
      apiBaseUrl: resolvedApiBaseUrl,
      socketUrl: resolvedSocketUrl,
      enableNetworkLogs: env != AppEnvironment.production && enableNetworkLogs,
    );
  }
}
