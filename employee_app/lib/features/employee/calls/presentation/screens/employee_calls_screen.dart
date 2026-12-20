import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/error/app_exception.dart';
import '../../../../../core/services/phone_dialer_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../domain/entities/call_log_entity.dart';
import '../../domain/entities/call_outcome.dart';
import '../../domain/repositories/calls_repository.dart';
import '../providers/calls_providers.dart';

class EmployeeCallsScreen extends ConsumerStatefulWidget {
  const EmployeeCallsScreen({super.key, this.showHistoryTitle = false});

  final bool showHistoryTitle;

  @override
  ConsumerState<EmployeeCallsScreen> createState() =>
      _EmployeeCallsScreenState();
}

class _EmployeeCallsScreenState extends ConsumerState<EmployeeCallsScreen> {
  final _phoneController = TextEditingController();
  List<CallLogEntity> _calls = const [];
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadCalls);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadCalls() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final result = await ref.read(getCallsUseCaseProvider)(
        const GetCallsParams(page: 1, limit: 50),
      );
      if (!mounted) return;
      setState(() {
        _calls = result.calls;
        _isLoading = false;
      });
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load call history. Please try again.';
      });
    }
  }

  Future<void> _startCall() async {
    final phone = _phoneController.text.trim();
    final result = await ref
        .read(phoneDialerServiceProvider)
        .launchDialer(phone);
    if (!mounted) return;

    if (!result.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message ?? 'Unable to open the phone dialer.'),
        ),
      );
      return;
    }

    _phoneController.text = result.normalizedNumber!;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'When your call ends, tap Log Call Result to save its outcome.',
        ),
      ),
    );
  }

  Future<void> _showLogCallDialog() async {
    if (_phoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a phone number first.')),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final durationController = TextEditingController();
    final notesController = TextEditingController();
    CallOutcome? outcome;

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Log Call Result'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_phoneController.text.trim()),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<CallOutcome>(
                    decoration: const InputDecoration(labelText: 'Outcome'),
                    items: CallOutcome.values
                        .map(
                          (item) => DropdownMenuItem(
                            value: item,
                            child: Text(item.label),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (value) => setDialogState(() => outcome = value),
                    validator: (value) =>
                        value == null ? 'Select the call outcome.' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: durationController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration in seconds',
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return null;
                      final duration = int.tryParse(text);
                      if (duration == null ||
                          duration < 0 ||
                          duration > 86400) {
                        return 'Enter a duration between 0 and 86400 seconds.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: notesController,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (shouldSave != true || outcome == null || !mounted) {
      durationController.dispose();
      notesController.dispose();
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref.read(createCallUseCaseProvider)(
        CreateCallParams(
          phoneNumber: _phoneController.text.trim(),
          outcome: outcome!,
          durationSeconds: int.tryParse(durationController.text.trim()) ?? 0,
          notes: notesController.text.trim(),
          calledAt: DateTime.now(),
        ),
      );
      _phoneController.clear();
      await _loadCalls();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Call result saved.')));
      }
    } on AppException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to save the call result.')),
        );
      }
    } finally {
      durationController.dispose();
      notesController.dispose();
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showCallDetails(CallLogEntity call) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Call Details', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            _DetailRow(label: 'Phone', value: call.phoneNumber),
            _DetailRow(label: 'Outcome', value: call.outcome.label),
            _DetailRow(
              label: 'Date',
              value: DateFormat.yMMMd().add_jm().format(
                call.calledAt.toLocal(),
              ),
            ),
            _DetailRow(
              label: 'Duration',
              value: '${call.durationSeconds} seconds',
            ),
            _DetailRow(label: 'Notes', value: call.notes ?? 'No notes'),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.showHistoryTitle ? 'Call History' : 'Calls'),
        actions: [
          IconButton(
            tooltip: 'Refresh calls',
            onPressed: _isLoading ? null : _loadCalls,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadCalls,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (!widget.showHistoryTitle) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Call a customer',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone number',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isSubmitting ? null : _startCall,
                              icon: const Icon(Icons.call_rounded),
                              label: const Text('Call'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _isSubmitting
                                  ? null
                                  : _showLogCallDialog,
                              icon: const Icon(Icons.note_add_outlined),
                              label: Text(
                                _isSubmitting ? 'Saving…' : 'Log Call Result',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
              Text(
                'Recent Calls',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_errorMessage != null)
                AppErrorView(
                  title: 'Call history unavailable',
                  message: _errorMessage!,
                  onRetry: _loadCalls,
                )
              else if (_calls.isEmpty)
                const AppEmptyView(
                  icon: Icons.call_outlined,
                  title: 'No calls yet',
                  subtitle: 'Calls you log will appear here.',
                )
              else
                ..._calls.map(
                  (call) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppCard(
                      onTap: () => _showCallDetails(call),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: AppColors.softBlueSurface,
                          child: const Icon(
                            Icons.call_made_rounded,
                            color: AppColors.employeePrimary,
                          ),
                        ),
                        title: Text(call.phoneNumber),
                        subtitle: Text(
                          '${call.outcome.label} • ${DateFormat.yMMMd().add_jm().format(call.calledAt.toLocal())}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
