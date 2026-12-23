import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../core/constants/storage_keys.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/error/dio_exception_mapper.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/services/phone_dialer_service.dart';
import '../../../../../core/storage/secure_storage_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../../../auth/presentation/providers/auth_session_provider.dart';
import '../../../dashboard/presentation/widgets/admin_side_drawer.dart';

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
          content: SingleChildScrollView(
            child: Column(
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
          ),
          actions: [
            TextButton(
              onPressed: () => _popDialog(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (employeeId == null) return;
                _popDialog(context, {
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
    // Same deferred disposal as _showFields: the route is still animating out
    // and the comment field still listens to this controller.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        comment.dispose();
      }),
    );
    if (values == null) return;
    await _mutate(
      () => _dio.post<dynamic>('/reviews', data: values),
      successMessage: 'Review added.',
    );
  }

  /// Pops a dialog on the next frame after releasing focus.
  ///
  /// Popping synchronously while a field is focused or freshly validated can
  /// trip Flutter's InheritedElement '_dependents.isEmpty' teardown assertion.
  void _popDialog(BuildContext dialogContext, [Object? result]) {
    FocusScope.of(dialogContext).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (dialogContext.mounted) {
        Navigator.of(dialogContext).pop(result);
      }
    });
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
            onPressed: () => _popDialog(context),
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
              _popDialog(context, result);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    // The dialog route stays mounted while its exit transition plays and its
    // fields keep listening to these controllers. Disposing them immediately
    // throws 'used after being disposed' during teardown, which cascades into
    // Flutter's InheritedElement '_dependents.isEmpty' assertion.
    final controllersToDispose = controllers.values.toList(growable: false);
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        for (final controller in controllersToDispose) {
          controller.dispose();
        }
      }),
    );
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
            onPressed: () => _popDialog(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => _popDialog(context, employeeId),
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

  static const List<({String value, String label})> _leadStatusOptions = [
    (value: 'PENDING', label: 'Pending'),
    (value: 'INTERESTED', label: 'Interested'),
    (value: 'NOT_INTERESTED', label: 'Not Interested'),
  ];

  String _formatLeadStatusHint(Object? rawStatus) {
    final raw = _text(rawStatus, fallback: 'Pending');
    return switch (raw) {
      'PENDING' => 'Pending',
      'INTERESTED' => 'Interested',
      'NOT_INTERESTED' => 'Not Interested',
      'CALLED' => 'Called',
      'FOLLOW_UP' => 'Follow-up',
      'COMPLETED' => 'Completed',
      'OVERDUE' => 'Overdue',
      _ => raw,
    };
  }

  Future<void> _updateLeadStatus(
    Map<String, dynamic> lead,
    String nextStatus,
  ) async {
    final id = lead['id'];
    if (_isSaving || id is! String || lead['status'] == nextStatus) return;

    // Optimistic update: reflect the new status immediately instead of
    // reloading the whole list; revert only if the request fails.
    final previousStatus = lead['status'];
    setState(() {
      _isSaving = true;
      lead['status'] = nextStatus;
    });
    try {
      await _dio.patch<dynamic>('/leads/$id', data: {'status': nextStatus});
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Lead status updated.')));
      }
    } on DioException catch (error) {
      if (mounted) {
        setState(() => lead['status'] = previousStatus);
        _showError(DioExceptionMapper.fromDioException(error).message);
      }
    } on AppException catch (error) {
      if (mounted) {
        setState(() => lead['status'] = previousStatus);
        _showError(error.message);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _callLead(Map<String, dynamic> lead) async {
    final rawNumber = lead['phone']?.toString();
    final normalized =
        UrlLauncherPhoneDialerService.normalizeDialableNumber(rawNumber);

    var calledDirectly = false;
    if (normalized != null) {
      try {
        calledDirectly =
            await FlutterPhoneDirectCaller.callNumber(normalized) ?? false;
      } catch (_) {
        calledDirectly = false;
      }
    }
    if (calledDirectly || !mounted) return;

    // Direct calling needs CALL_PHONE permission and telephony support; fall
    // back to the dialer when it is unavailable or was denied.
    final result = await ref
        .read(phoneDialerServiceProvider)
        .launchDialer(rawNumber);
    if (!mounted || result.isSuccess) return;

    _showError(result.message ?? 'Unable to open phone dialer.');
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
              onPressed: () => _popDialog(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => _popDialog(context, selectedCallId),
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
    if (widget.module == AdminModule.leads) {
      return _buildLeadCard(item);
    }
    if (widget.module == AdminModule.employees) {
      return _buildEmployeeCard(item);
    }
    if (widget.module == AdminModule.reviews) {
      return _buildReviewCard(item);
    }

    final details = _detailsFor(item);
    Widget? trailing;
    if (widget.module == AdminModule.followUps) {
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

  Future<void> _confirmLogoutAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout All Devices'),
        content: const Text(
          'This will revoke all active admin sessions across devices. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Logout All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authSessionProvider.notifier).logoutAll();
    }
  }

  Widget _buildEmployeeCard(Map<String, dynamic> item) {
    final theme = Theme.of(context);
    final employeeId = _text(item['id'], fallback: '');
    final isActive = item['isActive'] == true;
    final phone = item['phone'];

    return Container(
      key: employeeId.isNotEmpty
          ? Key('manage-employee-card-$employeeId')
          : null,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE3EF)),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md + 2,
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFF3E5B99),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.badge_outlined,
                color: AppColors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: AppSpacing.md + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _text(item['fullName']),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _text(item['email']),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.slate600,
                    ),
                  ),
                  if (phone is String && phone.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      phone,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs + 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? const Color(0xFF109E57)
                          : const Color(0xFF7D7E7F),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      isActive ? 'Active' : 'Inactive',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: employeeId.isNotEmpty
                  ? Key('manage-employee-toggle-$employeeId')
                  : null,
              tooltip: isActive ? 'Deactivate employee' : 'Activate employee',
              onPressed: _isSaving ? null : () => _toggleEmployee(item),
              icon: Icon(
                isActive
                    ? Icons.pause_circle_outline
                    : Icons.check_circle_outline,
                size: 28,
                color: const Color(0xFF475C85),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> item) {
    final theme = Theme.of(context);
    final rating = item['rating'] is int ? item['rating'] as int : 0;
    final clampedRating = rating.clamp(0, 5);
    final comment = _text(item['comment'], fallback: '');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFFEF3C7),
              foregroundColor: const Color(0xFFD97706),
              child: const Icon(Icons.star_rounded),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nestedText(item['employee'], 'fullName'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      for (var i = 0; i < 5; i++)
                        Icon(
                          i < clampedRating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 20,
                          color: i < clampedRating
                              ? const Color(0xFFF59E0B)
                              : AppColors.slate400,
                        ),
                    ],
                  ),
                  if (comment.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      comment,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Date: ${_date(item['createdAt'])}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.slate400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeadCard(Map<String, dynamic> item) {
    final theme = Theme.of(context);
    final leadId = _text(item['id'], fallback: '');
    final rawStatus = item['status'] is String
        ? item['status'] as String
        : null;
    final selectedStatus = _leadStatusOptions.any((o) => o.value == rawStatus)
        ? rawStatus
        : null;
    final assignedToName = _nestedText(item['assignedTo'], 'fullName');
    final isAssigned = assignedToName != '—';
    final callButtonColor = isAssigned
        ? const Color(0xFF1D4ED8)
        : const Color(0xFF0A445E);

    return Container(
      key: leadId.isNotEmpty ? Key('manage-lead-card-$leadId') : null,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE3EF)),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md + 2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(
                color: Color(0xFFC5D2E4),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_rounded,
                size: 30,
                color: Color(0xFF23396D),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _text(item['fullName']),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _text(item['phone']),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _text(item['companyName']),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.slate600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs + 2),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      Text(
                        'Status:',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.slate900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm + 2,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF0F9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFD0DCEB)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            key: leadId.isNotEmpty
                                ? Key('manage-lead-status-$leadId')
                                : null,
                            value: selectedStatus,
                            isDense: true,
                            hint: Text(
                              _formatLeadStatusHint(rawStatus),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.slate900,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            icon: const Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 20,
                              color: AppColors.slate900,
                            ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.slate900,
                              fontWeight: FontWeight.w700,
                            ),
                            dropdownColor: AppColors.white,
                            onChanged: _isSaving
                                ? null
                                : (nextValue) {
                                    if (nextValue != null) {
                                      unawaited(
                                        _updateLeadStatus(item, nextValue),
                                      );
                                    }
                                  },
                            items: _leadStatusOptions
                                .map(
                                  (option) => DropdownMenuItem<String>(
                                    value: option.value,
                                    child: Text(option.label),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs + 2),
                  Text(
                    'Assigned to: $assignedToName',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.slate900,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  key: leadId.isNotEmpty
                      ? Key('manage-lead-assign-$leadId')
                      : null,
                  tooltip: 'Assign lead',
                  visualDensity: VisualDensity.compact,
                  onPressed: _isSaving ? null : () => _assignLead(item),
                  icon: const Icon(
                    Icons.assignment_ind_outlined,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Material(
                  color: callButtonColor,
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: InkWell(
                    key: leadId.isNotEmpty
                        ? Key('manage-lead-call-$leadId')
                        : null,
                    customBorder: const CircleBorder(),
                    onTap: () => _callLead(item),
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(
                        Icons.call_rounded,
                        color: AppColors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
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
    final isLeads = widget.module == AdminModule.leads;
    final isEmployees = widget.module == AdminModule.employees;
    final useRoyalHeader = isLeads || isEmployees;

    return Scaffold(
      drawer: isEmployees
          ? AdminSideDrawer(onConfirmLogoutAll: _confirmLogoutAll)
          : null,
      backgroundColor: useRoyalHeader ? const Color(0xFFF3F6FB) : null,
      appBar: AppBar(
        backgroundColor: useRoyalHeader ? const Color(0xFF163278) : null,
        foregroundColor: useRoyalHeader ? AppColors.white : null,
        title: Text(widget.title),
        actions: [
          if (widget.module == AdminModule.recordings)
            IconButton(
              tooltip: 'Upload recording',
              onPressed: _isSaving ? null : _uploadRecording,
              icon: const Icon(Icons.upload_file_rounded),
            ),
          if (isEmployees) ...[
            IconButton(
              key: const Key('manage-employees-notifications-button'),
              tooltip: 'Notifications',
              onPressed: () => context.push(RoutePaths.adminNotifications),
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            IconButton(
              key: const Key('manage-employees-refresh-button'),
              tooltip: 'Refresh',
              onPressed: _isLoading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ] else ...[
            IconButton(
              key: isLeads ? const Key('manage-leads-refresh-button') : null,
              tooltip: 'Refresh',
              onPressed: _isLoading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
            if (isLeads)
              IconButton(
                key: const Key('manage-leads-notifications-button'),
                tooltip: 'Notifications',
                onPressed: () => context.push(RoutePaths.adminNotifications),
                icon: const Icon(Icons.notifications_none_rounded),
              ),
          ],
        ],
      ),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              backgroundColor: isLeads
                  ? const Color(0xFF0B4F4A)
                  : isEmployees
                  ? const Color(0xFF163278)
                  : null,
              foregroundColor: useRoyalHeader ? AppColors.white : null,
              shape: useRoyalHeader
                  ? RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    )
                  : null,
              onPressed: _isSaving ? null : _create,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                isEmployees
                    ? 'Add Employee'
                    : isLeads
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
