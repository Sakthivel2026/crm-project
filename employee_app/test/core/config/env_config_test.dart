import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/config/env_config.dart';

void main() {
  group('EnvConfig resolution', () {
    test('defaults to Android emulator 10.0.2.2:4000', () {
      final config = EnvConfig.resolve();
      expect(config.environment, AppEnvironment.development);
      expect(config.apiBaseUrl, 'http://10.0.2.2:4000/api/v1');
      expect(config.socketUrl, 'http://10.0.2.2:4000');
      expect(config.enableNetworkLogs, isTrue);
    });

    test('supports physical device LAN IP via API_HOST and API_PORT', () {
      final config = EnvConfig.resolve(
        apiHost: '192.168.1.42',
        apiPort: '4000',
      );
      expect(config.apiBaseUrl, 'http://192.168.1.42:4000/api/v1');
      expect(config.socketUrl, 'http://192.168.1.42:4000');
    });

    test('preserves explicit API_BASE_URL and SOCKET_URL overrides for production HTTPS', () {
      final config = EnvConfig.resolve(
        appEnv: 'production',
        apiHost: '192.168.1.42',
        apiBaseUrl: 'https://crm.example.com/api/v1',
        socketUrl: 'https://crm.example.com',
      );
      expect(config.environment, AppEnvironment.production);
      expect(config.apiBaseUrl, 'https://crm.example.com/api/v1');
      expect(config.socketUrl, 'https://crm.example.com');
      expect(config.enableNetworkLogs, isFalse);
    });
  });
}
