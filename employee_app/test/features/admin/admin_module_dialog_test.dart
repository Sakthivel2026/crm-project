import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/network/dio_client.dart';
import 'package:employee_app/features/admin/shared/presentation/screens/admin_module_screen.dart';

typedef _ResponseHandler = ResponseBody Function(RequestOptions options);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final _ResponseHandler _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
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

ResponseBody _handler(RequestOptions options) {
  final path = options.path;
  if (options.method == 'GET' && path == '/leads') {
    return _jsonResponse(200, {
      'success': true,
      'data': {
        'leads': <dynamic>[],
        'pagination': {'page': 1, 'limit': 50, 'total': 0},
      },
    });
  }
  if (options.method == 'GET' && path == '/admin/employees') {
    return _jsonResponse(200, {
      'success': true,
      'data': {
        'employees': <dynamic>[],
        'pagination': {'page': 1, 'limit': 100, 'total': 0},
      },
    });
  }
  if (options.method == 'POST' && path == '/leads') {
    return _jsonResponse(201, {
      'success': true,
      'data': {
        'lead': {'id': 'lead-1', 'fullName': 'Test Lead'},
      },
    });
  }
  if (options.method == 'POST' && path == '/admin/employees') {
    return _jsonResponse(201, {
      'success': true,
      'data': {
        'employee': {'id': 'emp-1', 'fullName': 'Test Employee'},
      },
    });
  }
  return _jsonResponse(404, {
    'success': false,
    'error': {'code': 'NOT_FOUND', 'message': 'not found'},
  });
}

Future<void> _pumpModuleScreen(
  WidgetTester tester, {
  required AdminModule module,
  required String title,
}) async {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'));
  dio.httpClientAdapter = _FakeHttpClientAdapter(_handler);
  addTearDown(dio.close);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [dioClientProvider.overrideWithValue(dio)],
      child: MaterialApp(
        home: AdminModuleScreen(module: module, title: title),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('add lead dialog saves without framework assertion', (
    tester,
  ) async {
    await _pumpModuleScreen(
      tester,
      module: AdminModule.leads,
      title: 'Manage Leads',
    );

    await tester.tap(find.text('Add Lead'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(4));

    await tester.enterText(fields.at(0), 'Test Lead');
    await tester.enterText(fields.at(1), '9876543210');
    await tester.pump();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final exception = tester.takeException();
    expect(exception, isNull, reason: 'Framework exception: $exception');
  });

  testWidgets('add employee dialog saves without framework assertion', (
    tester,
  ) async {
    await _pumpModuleScreen(
      tester,
      module: AdminModule.employees,
      title: 'Employee Management',
    );

    await tester.tap(find.text('Add Employee'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(4));

    await tester.enterText(fields.at(0), 'Test Employee');
    await tester.enterText(fields.at(1), 'emp@example.com');
    await tester.enterText(fields.at(2), 'Pass@1234');
    await tester.pump();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final exception = tester.takeException();
    expect(exception, isNull, reason: 'Framework exception: $exception');
  });
}
