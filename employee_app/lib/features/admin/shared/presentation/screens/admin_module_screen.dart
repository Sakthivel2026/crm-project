import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../../core/constants/storage_keys.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/error/dio_exception_mapper.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/storage/secure_storage_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';

enum AdminModule {
  employees,
  leads,
  calls,
  recordings,
  reports,
  reviews,
  followUps,
}

class AdminModuleScreen extends ConsumerStatefulWidget {
  const AdminModuleScreen({
    super.key,
    required this.module,
    required this.title,
  });

  final AdminModule module;
  final String title;

  @override
  ConsumerState<AdminModuleScreen> createState() => _AdminModuleScreenState();
}

class _AdminModuleScreenState extends ConsumerState<AdminModuleScreen> {
  List<Map<String, dynamic>> _items = const [];
  List<Map<String, dynamic>> _employees = const [];
  Map<String, int> _reportCounts = const {};
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  AudioPlayer? _audioPlayer;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  String? _playingRecordingId;

  Dio get _dio => ref.read(dioClientProvider);

  @override
  void initState() {
    super.initState();
    if (widget.module == AdminModule.recordings) {
      _audioPlayer = AudioPlayer();
      _playerStateSubscription = _audioPlayer!.playerStateStream.listen((
        state,
      ) {
        if (state.processingState == ProcessingState.completed && mounted) {
          setState(() => _playingRecordingId = null);
        }
      });
    }
    Future.microtask(_load);
  }

  @override
  void dispose() {
    unawaited(_playerStateSubscription?.cancel());
    final player = _audioPlayer;
    if (player != null) unawaited(player.dispose());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      if (widget.module == AdminModule.reports) {
        await _loadReports();
      } else {
        final response = await _dio.get<dynamic>(
          _endpoint,
          queryParameters: const {'page': 1, 'limit': 50},
        );
        final data = _dataMap(response.data);
        final rawItems = data[_collectionKey];
        if (rawItems is! List<dynamic>) {
          throw const FormatException('The server returned an invalid list.');
        }
        _items = rawItems.map(_recordMap).toList(growable: false);
        if (widget.module == AdminModule.leads ||
            widget.module == AdminModule.reviews ||
            widget.module == AdminModule.followUps) {
          _employees = await _fetchEmployees();
        }
      }
      if (mounted) setState(() => _isLoading = false);
    } on AppException catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = error.message;
        });
      }
    } on DioException catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = DioExceptionMapper.fromDioException(error).message;
        });
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = error.message;
        });
      }
    }
  }

  Future<void> _loadReports() async {
    final responses = await Future.wait([
      _dio.get<dynamic>(
        '/admin/employees',
        queryParameters: const {'page': 1, 'limit': 1},
      ),
      _dio.get<dynamic>(
        '/leads',
        queryParameters: const {'page': 1, 'limit': 1},
      ),
      _dio.get<dynamic>(
        '/calls',
        queryParameters: const {'page': 1, 'limit': 1},
      ),
      _dio.get<dynamic>(
        '/reviews',
        queryParameters: const {'page': 1, 'limit': 1},
      ),
    ]);

    final totals = <String, int>{};
    for (var index = 0; index < responses.length; index++) {
      final data = _dataMap(responses[index].data);
      final pagination = data['pagination'];
      if (pagination is! Map<String, dynamic> || pagination['total'] is! int) {
        throw const FormatException(
          'The server returned invalid report totals.',
        );
      }
      totals[_reportLabels[index]] = pagination['total'] as int;
    }
    _reportCounts = totals;
  }

  static const _reportLabels = ['Employees', 'Leads', 'Calls', 'Reviews'];

  String get _endpoint {
    switch (widget.module) {
      case AdminModule.employees:
        return '/admin/employees';
      case AdminModule.leads:
        return '/leads';
      case AdminModule.calls:
        return '/calls';
      case AdminModule.recordings:
        return '/recordings';
      case AdminModule.reports:
        return '/dashboard';
      case AdminModule.reviews:
        return '/reviews';
      case AdminModule.followUps:
        return '/follow-ups';
    }
  }

  String get _collectionKey {
    switch (widget.module) {
      case AdminModule.employees:
        return 'employees';
      case AdminModule.leads:
        return 'leads';
      case AdminModule.calls:
        return 'calls';
      case AdminModule.recordings:
        return 'recordings';
      case AdminModule.reports:
        return 'reports';
      case AdminModule.reviews:
        return 'reviews';
      case AdminModule.followUps:
        return 'followUps';
    }
  }

  Future<List<Map<String, dynamic>>> _fetchEmployees() async {
    final response = await _dio.get<dynamic>(
      '/admin/employees',
      queryParameters: const {'page': 1, 'limit': 100, 'isActive': true},
    );
    final rawEmployees = _dataMap(response.data)['employees'];
    if (rawEmployees is! List<dynamic>) {
      throw const FormatException(
        'The server returned an invalid employee list.',
      );
    }
    return rawEmployees.map(_recordMap).toList(growable: false);
  }

  Map<String, dynamic> _dataMap(dynamic response) {
    if (response is! Map<String, dynamic> || response['success'] != true) {
      throw const FormatException('Unexpected server response.');
    }
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Missing server response data.');
    }
    return data;
  }

  Map<String, dynamic> _recordMap(dynamic value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid item in server response.');
    }
    return value;
  }

  String _text(Object? value, {String fallback = '—'}) {
    if (value is String && value.trim().isNotEmpty) return value;
    if (value is num) return value.toString();
    if (value is bool) return value ? 'Active' : 'Inactive';
    return fallback;
  }

  String _nestedText(Object? value, String key) {
    if (value is Map<String, dynamic>) return _text(value[key]);
    return '—';
  }

  String _titleFor(Map<String, dynamic> item) {
    switch (widget.module) {
      case AdminModule.employees:
        return _text(item['fullName']);
      case AdminModule.leads:
        return _text(item['fullName']);
      case AdminModule.calls:
        return _text(item['phoneNumber']);
      case AdminModule.recordings:
        return _text(item['originalName']);
      case AdminModule.reports:
        return 'CRM Reports';
      case AdminModule.reviews:
        return '${_text(item['rating'])} / 5 rating';
      case AdminModule.followUps:
        return _nestedText(item['lead'], 'fullName');
    }
  }

  List<String> _detailsFor(Map<String, dynamic> item) {
    switch (widget.module) {
      case AdminModule.employees:
        return [
          _text(item['email']),
          if (item['phone'] is String) _text(item['phone']),
          item['isActive'] == true ? 'Active' : 'Inactive',
        ];
      case AdminModule.leads:
        return [
          _text(item['phone']),
          _text(item['companyName']),
          'Status: ${_text(item['status'])}',
          'Assigned to: ${_nestedText(item['assignedTo'], 'fullName')}',
        ];
      case AdminModule.calls:
        return [
          'Employee: ${_nestedText(item['employee'], 'fullName')}',
          'Outcome: ${_text(item['outcome'])}',
          'Duration: ${_text(item['durationSeconds'])} sec',
          'Date: ${_date(item['calledAt'])}',
        ];
      case AdminModule.recordings:
        return [
          'Size: ${_size(item['sizeBytes'])}',
          'Type: ${_text(item['mimeType'])}',
          'Uploaded: ${_date(item['createdAt'])}',
        ];
      case AdminModule.reports:
        return const [];
      case AdminModule.reviews:
        return [
          'Employee: ${_nestedText(item['employee'], 'fullName')}',
          _text(item['comment'], fallback: 'No written feedback'),
          'Date: ${_date(item['createdAt'])}',
        ];
      case AdminModule.followUps:
        return [
          'Employee: ${_nestedText(item['employee'], 'fullName')}',
          'Scheduled: ${_date(item['scheduledAt'])}',
          'Status: ${_text(item['status'])}',
          _text(item['notes'], fallback: 'No notes'),
        ];
    }
  }

  String _date(Object? value) {
    if (value is! String) return '—';
    final date = DateTime.tryParse(value);
    if (date == null) return '—';
    return DateFormat.yMMMd().add_jm().format(date.toLocal());
  }

  String _size(Object? value) {
    if (value is! num) return '—';
    return '${(value / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  bool get _canCreate =>
      widget.module == AdminModule.employees ||
      widget.module == AdminModule.leads ||
      widget.module == AdminModule.reviews;

  Future<void> _create() async {
    switch (widget.module) {
      case AdminModule.employees:
        await _createEmployee();
      case AdminModule.leads:
        await _createLead();
      case AdminModule.reviews:
        await _createReview();
      case AdminModule.calls:
      case AdminModule.recordings:
      case AdminModule.reports:
      case AdminModule.followUps:
        return;
    }
  }

  Future<void> _createEmployee() async {
    final values = await _showFields(
      title: 'Create Employee',
      fields: const [
        _FormFieldSpec('Full name', 'fullName'),
        _FormFieldSpec('Email address', 'email'),
        _FormFieldSpec('Temporary password', 'password', obscure: true),
        _FormFieldSpec('Phone (optional)', 'phone'),
      ],
    );
    if (values == null) return;
    await _mutate(
      () => _dio.post<dynamic>('/admin/employees', data: values),
      successMessage: 'Employee account created.',
    );
  }

  Future<void> _createLead() async {
    final values = await _showFields(
      title: 'Add Lead',
      fields: const [
        _FormFieldSpec('Full name', 'fullName'),
        _FormFieldSpec('Phone number', 'phone'),
        _FormFieldSpec('Company (optional)', 'companyName'),
        _FormFieldSpec('Email (optional)', 'email'),
      ],
    );
    if (values == null) return;
    await _mutate(
      () => _dio.post<dynamic>('/leads', data: values),
      successMessage: 'Lead created.',
    );
  }

  Future<void> _createReview() async {
    if (_employees.isEmpty) await _fetchEmployees();
    if (!mounted) return;
    String? employeeId;
    var rating = 5;
    final comment = TextEditingController();
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add Employee Review'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Employee'),
                items: _employees
                    .map(
                      (employee) => DropdownMenuItem(
                        value: employee['id'] as String?,
                        child: Text(_text(employee['fullName'])),
                      ),
                    )
                    .where((item) => item.value != null)
                    .toList(),
                onChanged: (value) => employeeId = value,
                validator: (value) =>
                    value == null ? 'Select an employee.' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int>(
                initialValue: rating,
                decoration: const InputDecoration(labelText: 'Rating'),
                items: List.generate(
                  5,
                  (index) => DropdownMenuItem(
                    value: index + 1,
                    child: Text('${index + 1} stars'),
                  ),
                ),
                onChanged: (value) {
                  if (value != null) setDialogState(() => rating = value);
                },
              ),
              TextField(
                controller: comment,
                maxLength: 2000,
                decoration: const InputDecoration(labelText: 'Feedback'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (employeeId == null) return;
                Navigator.pop(context, {
                  'employeeId': employeeId,
                  'rating': rating,
                  if (comment.text.trim().isNotEmpty)
                    'comment': comment.text.trim(),
                });
              },
              child: const Text('Save Review'),
            ),
          ],
        ),
      ),
    );
    comment.dispose();
    if (values == null) return;
    await _mutate(
      () => _dio.post<dynamic>('/reviews', data: values),
      successMessage: 'Review added.',
    );
  }

  Future<Map<String, dynamic>?> _showFields({
    required String title,
    required List<_FormFieldSpec> fields,
  }) async {
    final controllers = {
      for (final field in fields) field.key: TextEditingController(),
    };
    final formKey = GlobalKey<FormState>();
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final field in fields)
                  TextFormField(
                    controller: controllers[field.key],
                    obscureText: field.obscure,
                    keyboardType: field.key == 'email'
                        ? TextInputType.emailAddress
                        : TextInputType.text,
                    decoration: InputDecoration(labelText: field.label),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      final optional = field.label.contains('(optional)');
                      if (text.isEmpty && !optional) {
                        return 'This field is required.';
                      }
                      if (field.key == 'password' && text.length < 8) {
                        return 'Use at least 8 characters.';
                      }
                      if (field.key == 'password' &&
                          !RegExp(r'[A-Z]').hasMatch(text)) {
                        return 'Include an uppercase letter.';
                      }
                      if (field.key == 'password' &&
                          !RegExp(r'[^A-Za-z0-9\s]').hasMatch(text)) {
                        return 'Include a special character.';
                      }
                      if (field.key == 'email' &&
                          text.isNotEmpty &&
                          !text.contains('@')) {
                        return 'Enter a valid email address.';
                      }
                      return null;
                    },
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              // Release the dialog's focused field before its route is removed.
              // This prevents Flutter's InheritedElement teardown assertion on
              // Android when the keyboard is active.
              FocusScope.of(context).unfocus();
              Navigator.pop(context);
            },
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final result = <String, dynamic>{
                for (final field in fields)
                  if (controllers[field.key]!.text.trim().isNotEmpty)
                    field.key: controllers[field.key]!.text.trim(),
              };
              FocusScope.of(context).unfocus();
              Navigator.pop(context, result);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    for (final controller in controllers.values) {
      controller.dispose();
    }
    return values;
  }

  Future<void> _mutate(
    Future<Response<dynamic>> Function() request, {
    required String successMessage,
  }) async {
    setState(() => _isSaving = true);
    try {
      await request();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } on DioException catch (error) {
      _showError(DioExceptionMapper.fromDioException(error).message);
    } on AppException catch (error) {
      _showError(error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleEmployee(Map<String, dynamic> employee) async {
    final id = employee['id'];
    if (id is! String || employee['isActive'] is! bool) return;
    await _mutate(
      () => _dio.patch<dynamic>(
        '/admin/employees/$id/status',
        data: {'isActive': !(employee['isActive'] as bool)},
      ),
      successMessage: 'Employee status updated.',
    );
  }

  Future<void> _assignLead(Map<String, dynamic> lead) async {
    if (_employees.isEmpty) {
      _showError('No active employees are available to assign.');
      return;
    }
    String? employeeId;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assign Lead'),
        content: DropdownButtonFormField<String>(
          decoration: const InputDecoration(labelText: 'Employee'),
          items: _employees
              .where((employee) => employee['id'] is String)
              .map(
                (employee) => DropdownMenuItem(
                  value: employee['id'] as String,
                  child: Text(_text(employee['fullName'])),
                ),
              )
              .toList(),
          onChanged: (value) => employeeId = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, employeeId),
            child: const Text('Assign'),
          ),
        ],
      ),
    );
    final id = lead['id'];
    if (result == null || id is! String) return;
    await _mutate(
      () => _dio.patch<dynamic>(
        '/leads/$id/assign',
        data: {'employeeId': result},
      ),
      successMessage: 'Lead assigned.',
    );
  }

  Future<void> _advanceFollowUp(Map<String, dynamic> followUp) async {
    final id = followUp['id'];
    if (id is! String) return;
    final currentStatus = followUp['status'];
    final nextStatus = switch (currentStatus) {
      'PENDING' => 'COMPLETED',
      'COMPLETED' => 'MISSED',
      _ => 'PENDING',
    };
    await _mutate(
      () => _dio.patch<dynamic>(
        '/follow-ups/$id/status',
        data: {'status': nextStatus},
      ),
      successMessage: 'Follow-up status updated.',
    );
  }

  Future<void> _deleteRecording(Map<String, dynamic> recording) async {
    final id = recording['id'];
    if (id is! String) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Recording?'),
        content: const Text('This permanently deletes the recording file.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _mutate(
      () => _dio.delete<dynamic>('/admin/recordings/$id'),
      successMessage: 'Recording deleted.',
    );
  }

  Future<void> _toggleRecording(Map<String, dynamic> recording) async {
    final id = recording['id'];
    final player = _audioPlayer;
    if (id is! String || player == null) return;

    try {
      if (_playingRecordingId == id) {
        await player.pause();
        if (mounted) setState(() => _playingRecordingId = null);
        return;
      }

      final token = await ref
          .read(secureStorageProvider)
          .read(StorageKeys.accessToken);
      if (token == null || token.isEmpty) {
        throw const UnauthorizedException(
          'Please sign in again to play this recording.',
        );
      }

      final baseUrl = _dio.options.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final uri = Uri.parse('$baseUrl/recordings/$id/stream');
      await player.setAudioSource(
        AudioSource.uri(uri, headers: {'Authorization': 'Bearer $token'}),
      );
      if (mounted) setState(() => _playingRecordingId = id);
      await player.play();
    } on DioException catch (error) {
      _showError(DioExceptionMapper.fromDioException(error).message);
    } on AppException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError('Unable to play this recording.');
    }
  }

  Future<void> _uploadRecording() async {
    final picked = await FilePicker.pickFiles(type: FileType.audio);
    if (picked.isEmpty) return;
    final file = picked.single;

    try {
      final response = await _dio.get<dynamic>(
        '/calls',
        queryParameters: const {'page': 1, 'limit': 100},
      );
      final rawCalls = _dataMap(response.data)['calls'];
      if (rawCalls is! List<dynamic>) {
        throw const FormatException('Unable to load calls for this recording.');
      }
      final calls = rawCalls.map(_recordMap).toList(growable: false);
      if (calls.isEmpty) {
        _showError('Log a call before attaching a recording.');
        return;
      }

      if (!mounted) return;
      String? selectedCallId;
      final callId = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Attach Recording'),
          content: DropdownButtonFormField<String>(
            decoration: const InputDecoration(labelText: 'Call'),
            items: calls
                .where((call) => call['id'] is String)
                .map(
                  (call) => DropdownMenuItem(
                    value: call['id'] as String,
                    child: Text(
                      '${_text(call['phoneNumber'])} • ${_text(call['outcome'])}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) => selectedCallId = value,
          ),
          actions: [
            TextButton(
              onPressed: () {
                FocusScope.of(context).unfocus();
                Navigator.pop(context);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                FocusScope.of(context).unfocus();
                Navigator.pop(context, selectedCallId);
              },
              child: const Text('Upload'),
            ),
          ],
        ),
      );
      if (callId == null || !mounted) return;

      setState(() => _isSaving = true);
      final fileSize = file.lengthSync() ?? await file.length();
      if (fileSize == null || fileSize <= 0) {
        throw const FormatException(
          'The selected audio file is empty or unavailable.',
        );
      }
      final multipart = MultipartFile.fromStream(
        file.readAsByteStream,
        fileSize,
        filename: file.name,
      );
      await _dio.post<dynamic>(
        '/calls/$callId/recording',
        data: FormData.fromMap({'file': multipart}),
      );
      await _load();
      if (mounted) _showSuccess('Recording uploaded.');
    } on DioException catch (error) {
      _showError(DioExceptionMapper.fromDioException(error).message);
    } on AppException catch (error) {
      _showError(error.message);
    } on FormatException catch (error) {
      _showError(error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildReportCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - AppSpacing.md) / 2;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            for (final entry in _reportCounts.entries)
              SizedBox(
                width: width,
                child: StatSummaryCard(
                  label: entry.key,
                  value: '${entry.value}',
                  icon: _reportIcon(entry.key),
                  accentColor: AppColors.adminPrimary,
                ),
              ),
          ],
        );
      },
    );
  }

  IconData _reportIcon(String label) {
    switch (label) {
      case 'Employees':
        return Icons.badge_outlined;
      case 'Leads':
        return Icons.people_outline_rounded;
      case 'Calls':
        return Icons.call_outlined;
      default:
        return Icons.star_outline_rounded;
    }
  }

  Widget _buildItem(Map<String, dynamic> item) {
    final details = _detailsFor(item);
    Widget? trailing;
    if (widget.module == AdminModule.employees) {
      trailing = IconButton(
        tooltip: item['isActive'] == true
            ? 'Deactivate employee'
            : 'Activate employee',
        onPressed: _isSaving ? null : () => _toggleEmployee(item),
        icon: Icon(
          item['isActive'] == true
              ? Icons.pause_circle_outline
              : Icons.check_circle_outline,
          color: AppColors.adminPrimary,
        ),
      );
    } else if (widget.module == AdminModule.leads) {
      trailing = IconButton(
        tooltip: 'Assign lead',
        onPressed: _isSaving ? null : () => _assignLead(item),
        icon: const Icon(Icons.assignment_ind_outlined),
      );
    } else if (widget.module == AdminModule.followUps) {
      trailing = IconButton(
        tooltip: 'Update follow-up status',
        onPressed: _isSaving ? null : () => _advanceFollowUp(item),
        icon: const Icon(Icons.edit_outlined),
      );
    } else if (widget.module == AdminModule.recordings) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: _playingRecordingId == item['id']
                ? 'Pause recording'
                : 'Play recording',
            onPressed: _isSaving ? null : () => _toggleRecording(item),
            icon: Icon(
              _playingRecordingId == item['id']
                  ? Icons.pause_circle_outline_rounded
                  : Icons.play_circle_outline_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Delete recording',
            onPressed: _isSaving ? null : () => _deleteRecording(item),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: AppColors.adminPrimaryContainer,
              foregroundColor: AppColors.adminPrimary,
              child: Icon(_moduleIcon),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titleFor(item),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final detail in details)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        detail,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }

  IconData get _moduleIcon {
    switch (widget.module) {
      case AdminModule.employees:
        return Icons.badge_outlined;
      case AdminModule.leads:
        return Icons.people_outline_rounded;
      case AdminModule.calls:
        return Icons.call_outlined;
      case AdminModule.recordings:
        return Icons.play_circle_outline_rounded;
      case AdminModule.reports:
        return Icons.analytics_outlined;
      case AdminModule.reviews:
        return Icons.star_outline_rounded;
      case AdminModule.followUps:
        return Icons.event_repeat_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.module == AdminModule.recordings)
            IconButton(
              tooltip: 'Upload recording',
              onPressed: _isSaving ? null : _uploadRecording,
              icon: const Icon(Icons.upload_file_rounded),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              onPressed: _isSaving ? null : _create,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                widget.module == AdminModule.employees
                    ? 'Add Employee'
                    : widget.module == AdminModule.leads
                    ? 'Add Lead'
                    : 'Add Review',
              ),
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
              else if (widget.module == AdminModule.reports)
                _buildReportCards()
              else if (_items.isEmpty)
                AppEmptyView(
                  icon: _moduleIcon,
                  title: 'No ${widget.title.toLowerCase()} yet',
                  subtitle: widget.module == AdminModule.employees
                      ? 'Create an employee account to get started.'
                      : 'Records from your CRM will appear here.',
                )
              else
                ..._items.map(_buildItem),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormFieldSpec {
  const _FormFieldSpec(this.label, this.key, {this.obscure = false});

  final String label;
  final String key;
  final bool obscure;
}
