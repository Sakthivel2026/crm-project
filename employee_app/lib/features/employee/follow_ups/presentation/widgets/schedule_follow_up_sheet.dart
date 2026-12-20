import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_text_field.dart';
import '../../../leads/presentation/providers/lead_detail_provider.dart';
import '../../domain/entities/follow_up_entity.dart';
import '../../domain/entities/follow_up_schedule_validator.dart';

typedef DatePickerCallback = Future<DateTime?> Function(
  BuildContext context,
  DateTime initialDate,
  DateTime firstDate,
  DateTime lastDate,
);

typedef TimePickerCallback = Future<TimeOfDay?> Function(
  BuildContext context,
  TimeOfDay initialTime,
);

Future<FollowUpEntity?> showScheduleFollowUpSheet({
  required BuildContext context,
  required String leadId,
  required String leadName,
  FollowUpEntity? existingFollowUp,
  String? callLogId,
  DateTime Function()? clock,
  DatePickerCallback? datePicker,
  TimePickerCallback? timePicker,
}) {
  return showModalBottomSheet<FollowUpEntity?>(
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
          return ScheduleFollowUpSheet(
            leadName: leadName,
            existingFollowUp: existingFollowUp,
            isSubmitting: state.isSchedulingFollowUp,
            errorMessage: state.followUpMutationErrorMessage,
            onClearError: notifier.clearFollowUpMutationError,
            clock: clock,
            datePicker: datePicker,
            timePicker: timePicker,
            onSubmit: ({required scheduledAtUtc, notesInput}) {
              if (existingFollowUp != null) {
                return notifier.rescheduleFollowUp(
                  existing: existingFollowUp,
                  scheduledAt: scheduledAtUtc,
                  notesInput: notesInput,
                  clearNotes:
                      notesInput == null && existingFollowUp.notes != null,
                );
              }
              return notifier.scheduleFollowUp(
                scheduledAt: scheduledAtUtc,
                notesInput: notesInput,
                callLogId: callLogId,
              );
            },
          );
        },
      );
    },
  );
}

class ScheduleFollowUpSheet extends StatefulWidget {
  const ScheduleFollowUpSheet({
    super.key,
    required this.leadName,
    this.existingFollowUp,
    required this.onSubmit,
    this.isSubmitting = false,
    this.errorMessage,
    this.onClearError,
    this.clock,
    this.datePicker,
    this.timePicker,
  });

  final String leadName;
  final FollowUpEntity? existingFollowUp;
  final Future<FollowUpEntity?> Function({
    required DateTime scheduledAtUtc,
    String? notesInput,
  })
  onSubmit;
  final bool isSubmitting;
  final String? errorMessage;
  final VoidCallback? onClearError;
  final DateTime Function()? clock;
  final DatePickerCallback? datePicker;
  final TimePickerCallback? timePicker;

  @override
  State<ScheduleFollowUpSheet> createState() => _ScheduleFollowUpSheetState();
}

class _ScheduleFollowUpSheetState extends State<ScheduleFollowUpSheet> {
  static final DateFormat _dateFormat = DateFormat('EEE, dd MMM yyyy');

  final _notesController = TextEditingController();

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  String? _dateError;
  String? _timeError;
  String? _notesError;
  bool _localSubmitting = false;

  bool get _isEditing => widget.existingFollowUp != null;
  bool get _isBusy => _localSubmitting || widget.isSubmitting;
  DateTime _nowLocal() => (widget.clock?.call() ?? DateTime.now()).toLocal();

  @override
  void initState() {
    super.initState();
    final existing = widget.existingFollowUp;
    if (existing != null) {
      final localScheduled = existing.scheduledAt.toLocal();
      _selectedDate = DateTime(
        localScheduled.year,
        localScheduled.month,
        localScheduled.day,
      );
      _selectedTime = TimeOfDay.fromDateTime(localScheduled);
      if (existing.notes != null) {
        _notesController.text = existing.notes!;
      }
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    if (_isBusy) return;
    widget.onClearError?.call();

    final now = _nowLocal();
    final today = DateTime(now.year, now.month, now.day);
    final initial = (_selectedDate != null && !_selectedDate!.isBefore(today))
        ? _selectedDate!
        : today;
    final lastDate = DateTime(now.year + 2, now.month, now.day);

    final picked = widget.datePicker != null
        ? await widget.datePicker!(context, initial, today, lastDate)
        : await showDatePicker(
            context: context,
            initialDate: initial,
            firstDate: today,
            lastDate: lastDate,
          );

    if (!mounted || picked == null) return;

    setState(() {
      _selectedDate = DateTime(picked.year, picked.month, picked.day);
      _dateError = null;
      _timeError = null;
    });
  }

  Future<void> _pickTime() async {
    if (_isBusy) return;
    widget.onClearError?.call();

    final now = _nowLocal();
    final fallback = now.add(const Duration(hours: 1));
    final initial = _selectedTime ?? TimeOfDay.fromDateTime(fallback);

    final picked = widget.timePicker != null
        ? await widget.timePicker!(context, initial)
        : await showTimePicker(context: context, initialTime: initial);

    if (!mounted || picked == null) return;

    setState(() {
      _selectedTime = picked;
      _timeError = null;
    });
  }

  void _applyPreset(DateTime targetLocal) {
    if (_isBusy) return;
    widget.onClearError?.call();
    setState(() {
      _selectedDate = DateTime(
        targetLocal.year,
        targetLocal.month,
        targetLocal.day,
      );
      _selectedTime = TimeOfDay.fromDateTime(targetLocal);
      _dateError = null;
      _timeError = null;
    });
  }

  Future<void> _handleSubmit() async {
    if (_isBusy) return;

    widget.onClearError?.call();

    final validation = FollowUpScheduleValidator.validate(
      date: _selectedDate,
      time: _selectedTime,
      notes: _notesController.text,
      now: _nowLocal(),
    );

    if (!validation.isValid) {
      setState(() {
        _dateError = validation.dateError;
        _timeError = validation.timeError;
        _notesError = validation.notesError;
      });
      return;
    }

    setState(() {
      _dateError = null;
      _timeError = null;
      _notesError = null;
      _localSubmitting = true;
    });

    try {
      final result = await widget.onSubmit(
        scheduledAtUtc: validation.scheduledAtUtc!,
        notesInput: validation.normalizedNotes,
      );

      if (!mounted) return;

      if (result != null) {
        Navigator.of(context).pop(result);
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
    final now = _nowLocal();
    final validationSummary = _dateError ?? _timeError ?? _notesError;
    final displayError = validationSummary ?? widget.errorMessage;

    final inOneHour = now.add(const Duration(hours: 1));
    final tomorrowMorning = DateTime(now.year, now.month, now.day + 1, 10, 0);
    final nextWeekMorning = DateTime(now.year, now.month, now.day + 7, 10, 0);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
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
                    color: AppColors.statusFollowUpBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.event_repeat_rounded,
                    color: AppColors.statusFollowUp,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEditing
                            ? 'Reschedule Follow-up'
                            : 'Schedule Follow-up',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.slate900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.leadName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.slate600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Quick Presets',
              style: theme.textTheme.labelMedium?.copyWith(
                color: AppColors.slate600,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                ActionChip(
                  key: const Key('follow-up-preset-1h'),
                  label: const Text('In 1 hour'),
                  onPressed: _isBusy ? null : () => _applyPreset(inOneHour),
                ),
                ActionChip(
                  key: const Key('follow-up-preset-tomorrow'),
                  label: const Text('Tomorrow 10:00 AM'),
                  onPressed: _isBusy
                      ? null
                      : () => _applyPreset(tomorrowMorning),
                ),
                ActionChip(
                  key: const Key('follow-up-preset-next-week'),
                  label: const Text('Next Week'),
                  onPressed: _isBusy
                      ? null
                      : () => _applyPreset(nextWeekMorning),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    key: const Key('schedule-follow-up-date-button'),
                    icon: Icons.calendar_today_rounded,
                    label: 'Date *',
                    value: _selectedDate != null
                        ? _dateFormat.format(_selectedDate!)
                        : 'Select date',
                    hasValue: _selectedDate != null,
                    hasError: _dateError != null,
                    onTap: _isBusy ? null : _pickDate,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _PickerTile(
                    key: const Key('schedule-follow-up-time-button'),
                    icon: Icons.access_time_rounded,
                    label: 'Time *',
                    value: _selectedTime != null
                        ? _selectedTime!.format(context)
                        : 'Select time',
                    hasValue: _selectedTime != null,
                    hasError: _timeError != null,
                    onTap: _isBusy ? null : _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('schedule-follow-up-notes-field'),
              controller: _notesController,
              enabled: !_isBusy,
              labelText: 'Follow-up Note (optional)',
              hintText: 'Add reminder details or agenda for this follow-up',
              prefixIcon: Icons.note_alt_outlined,
              maxLines: 3,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_notesError != null) {
                  setState(() {
                    _notesError = null;
                  });
                }
                widget.onClearError?.call();
              },
            ),
            if (displayError != null && displayError.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                key: const Key('schedule-follow-up-error-banner'),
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
                    key: const Key('schedule-follow-up-submit-button'),
                    label: _isEditing ? 'Save Changes' : 'Schedule Follow-up',
                    icon: Icons.event_available_rounded,
                    isLoading: _isBusy,
                    onPressed: _isBusy ? null : _handleSubmit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.hasValue,
    required this.hasError,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool hasValue;
  final bool hasError;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = hasError
        ? AppColors.error
        : (hasValue ? AppColors.employeePrimary : AppColors.slate200);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.slate50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: hasError
                  ? AppColors.error
                  : (hasValue ? AppColors.employeePrimary : AppColors.slate600),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.slate600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: hasValue ? AppColors.slate900 : AppColors.slate400,
                      fontWeight: FontWeight.w600,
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
}
