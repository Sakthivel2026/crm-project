import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:employee_app/app/router/route_names.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/network/dio_client.dart';
import 'package:employee_app/core/services/phone_dialer_service.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/features/admin/shared/presentation/screens/admin_module_screen.dart';

class _FakePhoneDialerService implements PhoneDialerService {
  final List<String?> dialedNumbers = [];
  PhoneDialStatus nextStatus = PhoneDialStatus.launched;

  @override
  Future<PhoneDialResult> launchDialer(String? rawPhoneNumber) async {
    dialedNumbers.add(rawPhoneNumber);
    if (nextStatus != PhoneDialStatus.launched) {
      return PhoneDialResult(
        status: nextStatus,
        message: 'Unable to open phone dialer.',
      );
    }
    return PhoneDialResult(
      status: PhoneDialStatus.launched,
      normalizedNumber: rawPhoneNumber,
    );
  }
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
  group('Admin Manage Leads Screen', () {
    testWidgets(
      'renders themed Manage Leads cards, call button, notifications, and 3-option status dropdown',
      (tester) async {
        final leads = <Map<String, dynamic>>[
          {
            'id': 'lead-1',
            'fullName': 'Arun',
            'phone': '9942102730',
            'companyName': null,
            'status': 'PENDING',
            'assignedTo': {'id': 'emp-1', 'fullName': 'Mukesh'},
          },
          {
            'id': 'lead-2',
            'fullName': 'THILAK',
            'phone': '8778418088',
            'companyName': null,
            'status': 'FOLLOW_UP',
            'assignedTo': null,
          },
        ];

        final adapter = _FakeDioAdapter((options) async {
          if (options.method == 'GET' && options.path == '/leads') {
            return _jsonResponse(200, {
              'success': true,
              'data': {'leads': leads},
            });
          }
          if (options.method == 'GET' && options.path == '/admin/employees') {
            return _jsonResponse(200, {
              'success': true,
              'data': {
                'employees': [
                  {'id': 'emp-1', 'fullName': 'Mukesh', 'isActive': true},
                ],
              },
            });
          }
          if (options.method == 'PATCH' && options.path == '/leads/lead-1') {
            final body = options.data as Map<String, dynamic>;
            leads[0]['status'] = body['status'];
            return _jsonResponse(200, {
              'success': true,
              'data': {'lead': leads[0]},
            });
          }
          return _jsonResponse(404, {'success': false});
        });

        final dio = Dio(BaseOptions(baseUrl: 'https://example.test/api/v1'))
          ..httpClientAdapter = adapter;
        final dialer = _FakePhoneDialerService();
        final navigatedRoutes = <String>[];

        // Simulate direct calling being unavailable so the call button falls
        // back to the dialer service.
        const directCallerChannel = MethodChannel(
          'flutter_phone_direct_caller',
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(directCallerChannel, (call) async {
              return call.method == 'callNumber' ? false : null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(directCallerChannel, null);
        });

        final router = GoRouter(
          initialLocation: RoutePaths.adminLeads,
          routes: [
            GoRoute(
              path: RoutePaths.adminLeads,
              builder: (_, _) => const AdminModuleScreen(
                module: AdminModule.leads,
                title: 'Manage Leads',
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

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dioClientProvider.overrideWithValue(dio),
              phoneDialerServiceProvider.overrideWithValue(dialer),
            ],
            child: MaterialApp.router(
              theme: AppTheme.forRole(UserRole.admin),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Manage Leads'), findsOneWidget);
        expect(find.text('Arun'), findsOneWidget);
        expect(find.text('9942102730'), findsOneWidget);
        expect(find.text('Assigned to: Mukesh'), findsOneWidget);
        expect(find.text('THILAK'), findsOneWidget);
        expect(find.text('Assigned to: —'), findsOneWidget);
        expect(find.text('Add Lead'), findsOneWidget);

        // AppBar notifications icon navigates to admin notifications
        await tester.tap(
          find.byKey(const Key('manage-leads-notifications-button')),
        );
        await tester.pumpAndSettle();
        expect(navigatedRoutes, [RoutePaths.adminNotifications]);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Call button launches phone dialer with lead phone number
        await tester.tap(find.byKey(const Key('manage-lead-call-lead-1')));
        await tester.pumpAndSettle();
        expect(dialer.dialedNumbers, ['9942102730']);

        // Open status dropdown -> contains Pending, Interested, Not Interested
        await tester.tap(find.byKey(const Key('manage-lead-status-lead-1')));
        await tester.pumpAndSettle();
        expect(find.text('Pending'), findsWidgets);
        expect(find.text('Interested'), findsWidgets);
        expect(find.text('Not Interested'), findsWidgets);

        // Select "Not Interested" -> sends PATCH /leads/lead-1 with NOT_INTERESTED
        await tester.tap(find.text('Not Interested').last);
        await tester.pumpAndSettle();

        final patchRequest = adapter.requests.firstWhere(
          (req) => req.method == 'PATCH' && req.path == '/leads/lead-1',
        );
        expect(patchRequest.data, {'status': 'NOT_INTERESTED'});
        expect(find.text('Lead status updated.'), findsOneWidget);
      },
    );
  });
}
