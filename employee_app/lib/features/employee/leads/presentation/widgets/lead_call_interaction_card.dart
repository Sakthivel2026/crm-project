import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_card.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../../calls/domain/entities/call_log_entity.dart';
import '../../../calls/domain/entities/call_outcome.dart';
import '../providers/lead_detail_provider.dart';

class LeadCallInteractionCard extends StatelessWidget {
  const LeadCallInteractionCard({
    super.key,
    required this.phoneNumber,
    required this.latestCallStatus,
    this.latestCall,
    this.latestCallErrorMessage,
    this.hasDialedRecently = false,
    this.dialerErrorMessage,
    required this.onCallPressed,
    required this.onRecordOutcomePressed,
    this.onRetryLatestCall,
    this.onDismissDialerError,
    this.onDismissPostDialPrompt,
  });

  final String phoneNumber;
  final LeadLatestCallStatus latestCallStatus;
  final CallLogEntity? latestCall;
  final String? latestCallErrorMessage;
  final bool hasDialedRecently;
  final String? dialerErrorMessage;
  final VoidCallback onCallPressed;
  final VoidCallback onRecordOutcomePressed;
  final VoidCallback? onRetryLatestCall;
  final VoidCallback? onDismissDialerError;
  final VoidCallback? onDismissPostDialPrompt;

  static final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trimmedPhone = phoneNumber.trim();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.actionGreenBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.call_rounded,
                  color: AppColors.actionGreenFg,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Call & Latest Interaction',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trimmedPhone.isEmpty
                          ? 'No phone number registered'
                          : 'Open native dialer with registered phone',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (dialerErrorMessage != null && dialerErrorMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              key: const Key('lead-dialer-error-banner'),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.statusOverdueBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.error,
                    size: 18,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      dialerErrorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (onDismissDialerError != null)
                    InkWell(
                      onTap: onDismissDialerError,
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (hasDialedRecently) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              key: const Key('lead-post-dial-prompt'),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.softBlueSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.employeePrimary.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.phone_in_talk_rounded,
                        size: 18,
                        color: AppColors.employeePrimary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Dialer opened. Record your call outcome when finished.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.employeePrimaryDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (onDismissPostDialPrompt != null)
                        TextButton(
                          onPressed: onDismissPostDialPrompt,
                          child: const Text('Dismiss'),
                        ),
                      const SizedBox(width: AppSpacing.xs),
                      FilledButton.tonal(
                        key: const Key('lead-post-dial-record-button'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                        ),
                        onPressed: onRecordOutcomePressed,
                        child: const Text('Record Outcome'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppPrimaryButton(
                  key: const Key('lead-call-button'),
                  label: 'Call Customer',
                  icon: Icons.call_rounded,
                  onPressed: onCallPressed,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppSecondaryButton(
                  key: const Key('lead-record-call-button'),
                  label: 'Log Outcome',
                  icon: Icons.assignment_turned_in_outlined,
                  onPressed: onRecordOutcomePressed,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Latest Interaction',
            style: theme.textTheme.labelLarge?.copyWith(
              color: AppColors.slate900,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildLatestInteractionSection(theme),
        ],
      ),
    );
  }

  Widget _buildLatestInteractionSection(ThemeData theme) {
    switch (latestCallStatus) {
      case LeadLatestCallStatus.initial:
      case LeadLatestCallStatus.loading:
        return Container(
          key: const Key('lead-latest-call-loading'),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Loading latest call...',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.slate600,
                ),
              ),
            ],
          ),
        );
      case LeadLatestCallStatus.error:
        return Container(
          key: const Key('lead-latest-call-error'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.error,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  latestCallErrorMessage ??
                      'Unable to load latest call interaction.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.slate600,
                  ),
                ),
              ),
              if (onRetryLatestCall != null)
                TextButton(
                  onPressed: onRetryLatestCall,
                  child: const Text('Retry'),
                ),
            ],
          ),
        );
      case LeadLatestCallStatus.empty:
        return Container(
          key: const Key('lead-latest-call-empty'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.call_missed_outgoing_rounded,
                size: 18,
                color: AppColors.slate400,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'No calls recorded for this lead yet.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.slate600,
                  ),
                ),
              ),
            ],
          ),
        );
      case LeadLatestCallStatus.loaded:
        final call = latestCall;
        if (call == null) {
          return const SizedBox.shrink();
        }
        final trimmedNotes = call.notes?.trim();
        final employeeName = call.employee.fullName.trim();
        return Container(
          key: const Key('lead-latest-call-details'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CrmStatusBadge(
                    status: _mapOutcomeBadge(call.outcome),
                    label: call.outcome.label,
                  ),
                  const Spacer(),
                  Text(
                    _dateTimeFormat.format(call.calledAt.toLocal()),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.slate600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  _CompactMetaChip(
                    icon: Icons.timer_outlined,
                    text: 'Duration: ${_formatDuration(call.durationSeconds)}',
                  ),
                  _CompactMetaChip(
                    icon: Icons.phone_outlined,
                    text: call.phoneNumber,
                  ),
                  if (employeeName.isNotEmpty)
                    _CompactMetaChip(
                      icon: Icons.person_outline_rounded,
                      text: 'By $employeeName',
                    ),
                ],
              ),
              if (trimmedNotes != null && trimmedNotes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  trimmedNotes,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.slate900,
                  ),
                ),
              ],
            ],
          ),
        );
    }
  }

  static CrmStatusType _mapOutcomeBadge(CallOutcome outcome) {
    switch (outcome) {
      case CallOutcome.connected:
        return CrmStatusType.completed;
      case CallOutcome.noAnswer:
      case CallOutcome.busy:
        return CrmStatusType.pending;
      case CallOutcome.interested:
        return CrmStatusType.called;
      case CallOutcome.notInterested:
        return CrmStatusType.notInterested;
      case CallOutcome.callbackRequested:
        return CrmStatusType.followUp;
    }
  }

  static String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) {
      return '0s';
    }
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    if (minutes == 0) {
      return '${seconds}s';
    }
    if (seconds == 0) {
      return '${minutes}m';
    }
    return '${minutes}m ${seconds}s';
  }
}

class _CompactMetaChip extends StatelessWidget {
  const _CompactMetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.slate600),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.slate600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
