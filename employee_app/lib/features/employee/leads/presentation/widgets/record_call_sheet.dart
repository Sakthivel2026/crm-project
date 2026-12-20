import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_text_field.dart';
import '../../../calls/domain/entities/call_log_entity.dart';
import '../../../calls/domain/entities/call_outcome.dart';
import '../providers/lead_detail_provider.dart';

Future<CallLogEntity?> showRecordCallSheet({
  required BuildContext context,
  required String leadId,
  required String leadName,
  required String phoneNumber,
}) {
  return showModalBottomSheet<CallLogEntity?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(leadDetailProvider(leadId));
          final notifier = ref.read(leadDetailProvider(leadId).notifier);
          return RecordCallSheet(
            leadName: leadName,
            phoneNumber: phoneNumber,
            isSubmitting: state.isRecordingCall,
            errorMessage: state.recordCallErrorMessage,
            onClearError: notifier.clearRecordCallError,
            onSubmit:
                ({required outcome, required durationSeconds, notesInput}) {
                  return notifier.recordCall(
                    outcome: outcome,
                    durationSeconds: durationSeconds,
                    notesInput: notesInput,
                  );
                },
          );
        },
      );
    },
  );
}

class RecordCallSheet extends StatefulWidget {
  const RecordCallSheet({
    super.key,
    required this.leadName,
    required this.phoneNumber,
    required this.onSubmit,
    this.isSubmitting = false,
    this.errorMessage,
    this.onClearError,
  });

  final String leadName;
  final String phoneNumber;
  final Future<CallLogEntity?> Function({
    required CallOutcome outcome,
    required int durationSeconds,
    String? notesInput,
  })
  onSubmit;
  final bool isSubmitting;
  final String? errorMessage;
  final VoidCallback? onClearError;

  @override
  State<RecordCallSheet> createState() => _RecordCallSheetState();
}

class _RecordCallSheetState extends State<RecordCallSheet> {
  final _formKey = GlobalKey<FormState>();
  final _durationController = TextEditingController();
  final _notesController = TextEditingController();

  CallOutcome? _selectedOutcome;
  String? _localValidationError;
  bool _localSubmitting = false;

  bool get _isBusy => _localSubmitting || widget.isSubmitting;

  @override
  void dispose() {
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isBusy) {
      return;
    }

    widget.onClearError?.call();

    if (_selectedOutcome == null) {
      setState(() {
        _localValidationError = 'Please select a call outcome.';
      });
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final durationText = _durationController.text.trim();
    final durationSeconds = durationText.isEmpty ? 0 : int.parse(durationText);

    setState(() {
      _localValidationError = null;
      _localSubmitting = true;
    });

    try {
      final created = await widget.onSubmit(
        outcome: _selectedOutcome!,
        durationSeconds: durationSeconds,
        notesInput: _notesController.text,
      );

      if (!mounted) {
        return;
      }

      if (created != null) {
        Navigator.of(context).pop(created);
        return;
      }
    } finally {
      if (mounted) {
        setState(() {
          _localSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final displayError = _localValidationError ?? widget.errorMessage;
    final trimmedPhone = widget.phoneNumber.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.slate300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.softBlueSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.phone_callback_rounded,
                      color: AppColors.employeePrimary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Record Call Outcome',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.slate900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          trimmedPhone.isEmpty
                              ? widget.leadName
                              : '${widget.leadName} • $trimmedPhone',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.slate600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Call Outcome *',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.slate900,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: CallOutcome.values
                    .map((outcome) {
                      final selected = _selectedOutcome == outcome;
                      return ChoiceChip(
                        key: Key('call-outcome-${outcome.apiValue}'),
                        label: Text(outcome.label),
                        selected: selected,
                        onSelected: _isBusy
                            ? null
                            : (isSelected) {
                                setState(() {
                                  _selectedOutcome = isSelected
                                      ? outcome
                                      : null;
                                  _localValidationError = null;
                                });
                                widget.onClearError?.call();
                              },
                        selectedColor: AppColors.employeePrimaryContainer,
                        backgroundColor: AppColors.slate50,
                        labelStyle: TextStyle(
                          color: selected
                              ? AppColors.employeePrimaryDark
                              : AppColors.slate900,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        side: BorderSide(
                          color: selected
                              ? AppColors.employeePrimary
                              : AppColors.slate200,
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                key: const Key('record-call-duration-field'),
                controller: _durationController,
                enabled: !_isBusy,
                labelText: 'Duration in seconds (optional)',
                hintText: 'e.g. 120',
                prefixIcon: Icons.timer_outlined,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_localValidationError != null) {
                    setState(() {
                      _localValidationError = null;
                    });
                  }
                  widget.onClearError?.call();
                },
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return null;
                  }
                  final parsed = int.tryParse(trimmed);
                  if (parsed == null) {
                    return 'Enter a valid whole number of seconds.';
                  }
                  if (parsed < 0 || parsed > 86400) {
                    return 'Duration must be between 0 and 86400 seconds.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                key: const Key('record-call-notes-field'),
                controller: _notesController,
                enabled: !_isBusy,
                labelText: 'Call Notes (optional)',
                hintText: 'Summarize what was discussed or next steps',
                prefixIcon: Icons.notes_rounded,
                maxLines: 3,
                textInputAction: TextInputAction.done,
                onChanged: (_) => widget.onClearError?.call(),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.length > 2000) {
                    return 'Call notes cannot exceed 2000 characters.';
                  }
                  return null;
                },
              ),
              if (displayError != null && displayError.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  key: const Key('record-call-error-banner'),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.statusOverdueBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.error,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          displayError,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: AppSecondaryButton(
                      label: 'Cancel',
                      onPressed: _isBusy
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: AppPrimaryButton(
                      key: const Key('record-call-submit-button'),
                      label: 'Save Call Outcome',
                      icon: Icons.check_rounded,
                      isLoading: _isBusy,
                      onPressed: _isBusy ? null : _handleSubmit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
