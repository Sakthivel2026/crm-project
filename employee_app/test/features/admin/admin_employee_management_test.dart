import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:employee_app/app/router/route_names.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/network/dio_client.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/features/admin/dashboard/presentation/widgets/admin_side_drawer.dart';
import 'package:employee_app/features/admin/shared/presentation/screens/admin_module_screen.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/auth/presentation/providers/auth_session_provider.dart';

class _TestSocketService extends SocketService {
  _TestSocketService() : super(env: EnvConfig.load());

  @override
  void connect({String? accessToken}) {}

  @override
  void disconnect() {}
}

class _AdminFakeAuthRepository implements AuthRepository {
  _AdminFakeAuthRepository(this.adminUser);

  final AuthUser adminUser;

  @override
  Future<AuthTokens?> getStoredTokens() async => const AuthTokens(
    accessToken: 'admin-access',
    refreshToken: 'admin-refresh',
  );

  @override
  Future<AuthUser> getProfile() async => adminUser;

  @override
  Future<UserRole?> getStoredRole() async => adminUser.role;

  @override
  Future<void> clearStoredSession() async {}

  @override
  Future<void> logout() async {}

  @override
  Future<int> logoutAll() async => 1;

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
  }) => throw UnimplementedError();

  @override
  Future<AuthSessionResult> refreshTokens({required String refreshToken}) =>
      throw UnimplementedError();

  @override
  Future<String> forgotPassword({required String email}) async => '';

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async => '';

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async => '';
}

class _FakeDioAdapter implements HttpClientAdapter {
  _FakeDioAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  final adminUser = AuthUser(
    id: 'admin-1',
    email: 'sakthivel.wrk@gmail.com',
    fullName: 'Sakthivel k',
    role: UserRole.admin,
    isActive: true,
    createdAt: DateTime.utc(2026, 12, 18),
  );

  group('Admin Employee Management Screen', () {
    testWidgets(
      'renders themed employee cards, Active/Inactive badges, side drawer, notifications, and status toggle',
      (tester) async {
        final employees = <Map<String, dynamic>>[
          {
            'id': 'emp-1',
            'fullName': 'Karthik',
            'email': 'karthi33@gmail.com',
            'isActive': true,
          },
          {
            'id': 'emp-2',
            'fullName': 'Praveen',
            'email': 'praveen23@gmail.com',
            'isActive': false,
          },
        ];

        final adapter = _FakeDioAdapter((options) async {
          if (options.method == 'GET' && options.path == '/admin/employees') {
            return _jsonResponse(200, {
              'success': true,
              'data': {'employees': employees},
            });
          }
          if (options.method == 'PATCH' &&
              options.path == '/admin/employees/emp-1/status') {
            final body = options.data as Map<String, dynamic>;
            employees[0]['isActive'] = body['isActive'];
            return _jsonResponse(200, {
              'success': true,
              'data': {'employee': employees[0]},
            });
          }
          return _jsonResponse(404, {'success': false});
        });

        final dio = Dio(BaseOptions(baseUrl: 'https://example.test/api/v1'))
          ..httpClientAdapter = adapter;
        final navigatedRoutes = <String>[];

        final router = GoRouter(
          initialLocation: RoutePaths.adminEmployees,
          routes: [
            GoRoute(
              path: RoutePaths.adminEmployees,
              builder: (_, _) => const AdminModuleScreen(
                module: AdminModule.employees,
                title: 'Employee Management',
              ),
            ),
            GoRoute(
              path: RoutePaths.adminNotifications,
              builder: (_, _) {
                navigatedRoutes.add(RoutePaths.adminNotifications);
                return Scaffold(
                  appBar: AppBar(title: const Text('Notifications')),
                );
              },
            ),
          ],
        );
        addTearDown(router.dispose);

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _AdminFakeAuthRepository(adminUser),
            ),
            socketServiceProvider.overrideWithValue(_TestSocketService()),
            dioClientProvider.overrideWithValue(dio),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authSessionProvider.notifier).initialize();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.forRole(UserRole.admin),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Employee Management'), findsOneWidget);
        expect(find.text('Karthik'), findsOneWidget);
        expect(find.text('karthi33@gmail.com'), findsOneWidget);
        expect(find.text('Active'), findsOneWidget);
        expect(find.text('Praveen'), findsOneWidget);
        expect(find.text('praveen23@gmail.com'), findsOneWidget);
        expect(find.text('Inactive'), findsOneWidget);
        expect(find.text('Add Employee'), findsOneWidget);

        // Open side drawer from leading hamburger menu
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
        expect(find.byType(AdminSideDrawer), findsOneWidget);
        await tester.tap(find.byTooltip('Close Menu'));
        await tester.pumpAndSettle();

        // Notifications button navigates to admin notifications
        await tester.tap(
          find.byKey(const Key('manage-employees-notifications-button')),
        );
        await tester.pumpAndSettle();
        expect(navigatedRoutes, [RoutePaths.adminNotifications]);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Toggle active status on emp-1
        await tester.tap(find.byKey(const Key('manage-employee-toggle-emp-1')));
        await tester.pumpAndSettle();

        final patchRequest = adapter.requests.firstWhere(
          (req) =>
              req.method == 'PATCH' &&
              req.path == '/admin/employees/emp-1/status',
        );
        expect(patchRequest.data, {'isActive': false});
        expect(find.text('Employee status updated.'), findsOneWidget);
      },
    );
  });
}
