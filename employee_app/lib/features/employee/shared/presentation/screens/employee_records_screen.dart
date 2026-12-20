import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/error/app_exception.dart';
import '../../../../../core/error/dio_exception_mapper.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';

enum EmployeeRecordModule { customers, followUps, tasks, notifications }

class EmployeeRecordsScreen extends ConsumerStatefulWidget {
  const EmployeeRecordsScreen({
    super.key,
    required this.module,
    required this.title,
  });

  final EmployeeRecordModule module;
  final String title;

  @override
  ConsumerState<EmployeeRecordsScreen> createState() =>
      _EmployeeRecordsScreenState();
}

class _EmployeeRecordsScreenState extends ConsumerState<EmployeeRecordsScreen> {
  List<Map<String, dynamic>> _records = const [];
  bool _isLoading = true;
  String? _errorMessage;

  Dio get _dio => ref.read(dioClientProvider);

  String get _endpoint {
    switch (widget.module) {
      case EmployeeRecordModule.customers:
        return '/customers';
      case EmployeeRecordModule.followUps:
        return '/follow-ups';
      case EmployeeRecordModule.tasks:
        return '/tasks';
      case EmployeeRecordModule.notifications:
        return '/notifications';
    }
  }

  String get _collectionKey {
    switch (widget.module) {
      case EmployeeRecordModule.customers:
        return 'customers';
      case EmployeeRecordModule.followUps:
        return 'followUps';
      case EmployeeRecordModule.tasks:
        return 'tasks';
      case EmployeeRecordModule.notifications:
        return 'notifications';
    }
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final response = await _dio.get<dynamic>(
        _endpoint,
        queryParameters: const {'page': 1, 'limit': 50},
      );
      final body = response.data;
      if (body is! Map<String, dynamic> || body['success'] != true) {
        throw const FormatException('Unexpected server response.');
      }
      final data = body['data'];
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Missing response data.');
      }
      final rawRecords = data[_collectionKey];
      if (rawRecords is! List<dynamic>) {
        throw const FormatException('Invalid records list.');
      }
      final records = rawRecords
          .map((record) {
            if (record is! Map<String, dynamic>) {
              throw const FormatException('Invalid record in server response.');
            }
            return record;
          })
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _records = records;
        _isLoading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = DioExceptionMapper.fromDioException(error).message;
      });
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error.message;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error.message;
      });
    }
  }

  String _text(Object? value, {String fallback = '—'}) {
    if (value is String && value.trim().isNotEmpty) return value;
    if (value is num) return value.toString();
    return fallback;
  }

  String _date(Object? value) {
    if (value is! String) return '—';
    final date = DateTime.tryParse(value);
    return date == null
        ? '—'
        : DateFormat.yMMMd().add_jm().format(date.toLocal());
  }

  String _nested(Object? value, String key) {
    if (value is Map<String, dynamic>) return _text(value[key]);
    return '—';
  }

  String _recordTitle(Map<String, dynamic> record) {
    switch (widget.module) {
      case EmployeeRecordModule.customers:
        return _text(record['fullName']);
      case EmployeeRecordModule.followUps:
        return _nested(record['lead'], 'fullName');
      case EmployeeRecordModule.tasks:
        return _text(record['title']);
      case EmployeeRecordModule.notifications:
        return _text(record['title']);
    }
  }

  String get _emptyTitle {
    switch (widget.module) {
      case EmployeeRecordModule.customers:
        return 'No customers yet';
      case EmployeeRecordModule.followUps:
        return 'No scheduled follow-ups';
      case EmployeeRecordModule.tasks:
        return 'No assigned tasks';
      case EmployeeRecordModule.notifications:
        return 'You are all caught up';
    }
  }

  List<String> _recordDetails(Map<String, dynamic> record) {
    switch (widget.module) {
      case EmployeeRecordModule.customers:
        return [
          _text(record['companyName']),
          _text(record['phone']),
          _text(record['email']),
          _text(record['city']),
        ];
      case EmployeeRecordModule.followUps:
        return [
          'Scheduled: ${_date(record['scheduledAt'])}',
          'Status: ${_text(record['status'])}',
          _text(record['notes'], fallback: 'No notes'),
        ];
      case EmployeeRecordModule.tasks:
        return [
          _text(record['description'], fallback: 'No description'),
          'Status: ${_text(record['status'])}',
          'Due: ${_date(record['dueDate'])}',
        ];
      case EmployeeRecordModule.notifications:
        return [
          _text(record['message']),
          _date(record['createdAt']),
          record['isRead'] == true ? 'Read' : 'Unread',
        ];
    }
  }

  Future<void> _updateStatus(Map<String, dynamic> record) async {
    final id = record['id'];
    if (id is! String) return;
    String endpoint;
    Map<String, dynamic> body;
    if (widget.module == EmployeeRecordModule.followUps) {
      endpoint = '/follow-ups/$id/status';
      body = {'status': 'COMPLETED'};
    } else if (widget.module == EmployeeRecordModule.tasks) {
      endpoint = '/tasks/$id/status';
      final status = record['status'];
      body = {'status': status == 'PENDING' ? 'IN_PROGRESS' : 'COMPLETED'};
    } else {
      return;
    }

    await _mutate(() => _dio.patch<dynamic>(endpoint, data: body));
  }

  Future<void> _markRead(Map<String, dynamic> record) async {
    final id = record['id'];
    if (id is! String) return;
    await _mutate(() => _dio.patch<dynamic>('/notifications/$id/read'));
  }

  Future<void> _markAllRead() async {
    await _mutate(() => _dio.patch<dynamic>('/notifications/read-all'));
  }

  Future<void> _mutate(Future<Response<dynamic>> Function() request) async {
    try {
      await request();
      await _load();
    } on DioException catch (error) {
      _showMessage(DioExceptionMapper.fromDioException(error).message);
    } on AppException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _createCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final company = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Customer'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Enter the customer name.'
                      : null,
                ),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                  validator: (value) => (value?.trim().length ?? 0) < 6
                      ? 'Enter a valid phone number.'
                      : null,
                ),
                TextField(
                  controller: company,
                  decoration: const InputDecoration(
                    labelText: 'Company (optional)',
                  ),
                ),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (optional)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              Navigator.pop(context, {
                'fullName': name.text.trim(),
                'phone': phone.text.trim(),
                if (company.text.trim().isNotEmpty)
                  'companyName': company.text.trim(),
                if (email.text.trim().isNotEmpty) 'email': email.text.trim(),
              });
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    phone.dispose();
    email.dispose();
    company.dispose();
    if (values == null) return;
    try {
      await _dio.post<dynamic>('/customers', data: values);
      await _load();
      _showMessage('Customer saved.');
    } on DioException catch (error) {
      _showMessage(DioExceptionMapper.fromDioException(error).message);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildRecord(Map<String, dynamic> record) {
    final canUpdateStatus =
        (widget.module == EmployeeRecordModule.followUps &&
            record['status'] == 'PENDING') ||
        (widget.module == EmployeeRecordModule.tasks &&
            record['status'] != 'COMPLETED');
    final isUnread =
        widget.module == EmployeeRecordModule.notifications &&
        record['isRead'] != true;

    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Icon(_icon)),
        title: Text(_recordTitle(record)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(_recordDetails(record).where((e) => e != '—').join('\n')),
        ),
        isThreeLine: true,
        trailing: canUpdateStatus
            ? IconButton(
                tooltip: 'Update status',
                onPressed: () => _updateStatus(record),
                icon: const Icon(Icons.check_circle_outline_rounded),
              )
            : isUnread
            ? IconButton(
                tooltip: 'Mark as read',
                onPressed: () => _markRead(record),
                icon: const Icon(Icons.mark_email_read_outlined),
              )
            : null,
      ),
    );
  }

  IconData get _icon {
    switch (widget.module) {
      case EmployeeRecordModule.customers:
        return Icons.person_outline_rounded;
      case EmployeeRecordModule.followUps:
        return Icons.event_repeat_rounded;
      case EmployeeRecordModule.tasks:
        return Icons.checklist_rounded;
      case EmployeeRecordModule.notifications:
        return Icons.notifications_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.module == EmployeeRecordModule.notifications)
            IconButton(
              tooltip: 'Mark all as read',
              onPressed: _isLoading ? null : _markAllRead,
              icon: const Icon(Icons.done_all_rounded),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: widget.module == EmployeeRecordModule.customers
          ? FloatingActionButton.extended(
              onPressed: _createCustomer,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add Customer'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_errorMessage != null)
                AppErrorView(
                  title: '${widget.title} unavailable',
                  message: _errorMessage!,
                  onRetry: _load,
                )
              else if (_records.isEmpty)
                AppEmptyView(
                  icon: _icon,
                  title: _emptyTitle,
                  subtitle: 'New records will appear here.',
                )
              else
                ..._records.map(_buildRecord),
            ],
          ),
        ),
      ),
    );
  }
}
