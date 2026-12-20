import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/app_card.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../../leads/presentation/providers/lead_detail_provider.dart';
import '../../domain/entities/follow_up_entity.dart';
import '../../domain/entities/follow_up_status.dart';

class LeadFollowUpsCard extends StatelessWidget {
  const LeadFollowUpsCard({
    super.key,
    required this.followUpsStatus,
    required this.followUps,
    this.followUpsErrorMessage,
    this.mutationErrorMessage,
    this.mutatingFollowUpId,
    required this.onSchedulePressed,
    required this.onReschedulePressed,
    required this.onMarkCompletedPressed,
    required this.onCancelFollowUpPressed,
    required this.onRetry,
    this.onDismissMutationError,
    this.clock,
  });

  final LeadFollowUpsStatus followUpsStatus;
  final List<FollowUpEntity> followUps;
  final String? followUpsErrorMessage;
  final String? mutationErrorMessage;
  final String? mutatingFollowUpId;
  final VoidCallback onSchedulePressed;
  final ValueChanged<FollowUpEntity> onReschedulePressed;
  final ValueChanged<FollowUpEntity> onMarkCompletedPressed;
  final ValueChanged<FollowUpEntity> onCancelFollowUpPressed;
  final VoidCallback onRetry;
  final VoidCallback? onDismissMutationError;
  final DateTime Function()? clock;

  static final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = clock?.call() ?? DateTime.now();

    final overdueList = followUps
        .where(
          (item) =>
              item.isOverdueAt(now) || item.status == FollowUpStatus.missed,
        )
        .toList(growable: false);
    final upcomingList = followUps
        .where((item) => item.isUpcomingAt(now))
        .toList(growable: false);
    final completedList = followUps
        .where((item) => item.status == FollowUpStatus.completed)
        .toList(growable: false);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.statusFollowUpBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.event_repeat_rounded,
                  color: AppColors.statusFollowUp,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Follow-ups & Reminders',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _buildHeaderSubtitle(
                        upcomingCount: upcomingList.length,
                        overdueCount: overdueList.length,
                        completedCount: completedList.length,
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                key: const Key('lead-schedule-follow-up-button'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 38)),
                onPressed: onSchedulePressed,
                icon: const Icon(Icons.add_alarm_rounded, size: 18),
                label: const Text('Schedule'),
              ),
            ],
          ),
          if (overdueList.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _ReminderBanner(
              key: const Key('lead-follow-up-overdue-banner'),
              icon: Icons.warning_amber_rounded,
              title: overdueList.length == 1
                  ? 'Overdue Follow-up Reminder'
                  : '${overdueList.length} Overdue Follow-ups',
              subtitle:
                  'Scheduled for ${_dateTimeFormat.format(overdueList.first.scheduledAt.toLocal())}. Follow up or reschedule now.',
              foregroundColor: AppColors.statusOverdue,
              backgroundColor: AppColors.statusOverdueBg,
            ),
          ] else if (upcomingList.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _ReminderBanner(
              key: const Key('lead-follow-up-upcoming-banner'),
              icon: Icons.notifications_active_outlined,
              title: upcomingList.first.isDueSoonAt(now)
                  ? 'Upcoming Follow-up Reminder (${_formatTimeRemaining(upcomingList.first.scheduledAt, now)})'
                  : 'Scheduled Follow-up',
              subtitle: _dateTimeFormat.format(
                upcomingList.first.scheduledAt.toLocal(),
              ),
              foregroundColor: AppColors.statusFollowUp,
              backgroundColor: AppColors.statusFollowUpBg,
            ),
          ],
          if (mutationErrorMessage != null &&
              mutationErrorMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              key: const Key('lead-follow-up-mutation-error-banner'),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.statusOverdueBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.error,
                    size: 18,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      mutationErrorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (onDismissMutationError != null)
                    InkWell(
                      onTap: onDismissMutationError,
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
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          _buildContent(context, theme, now),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, ThemeData theme, DateTime now) {
    switch (followUpsStatus) {
      case LeadFollowUpsStatus.initial:
      case LeadFollowUpsStatus.loading:
        return Container(
          key: const Key('lead-follow-ups-loading'),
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
                'Loading follow-ups...',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.slate600,
                ),
              ),
            ],
          ),
        );
      case LeadFollowUpsStatus.error:
        return Container(
          key: const Key('lead-follow-ups-error'),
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
                  followUpsErrorMessage ?? 'Unable to load follow-ups.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.slate600,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        );
      case LeadFollowUpsStatus.empty:
        return Container(
          key: const Key('lead-follow-ups-empty'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.event_note_outlined,
                size: 18,
                color: AppColors.slate400,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'No follow-ups scheduled for this lead yet.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.slate600,
                  ),
                ),
              ),
            ],
          ),
        );
      case LeadFollowUpsStatus.loaded:
        return Column(
          children: [
            for (var i = 0; i < followUps.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              _FollowUpItemTile(
                followUp: followUps[i],
                now: now,
                isMutating: mutatingFollowUpId == followUps[i].id,
                anyMutating: mutatingFollowUpId != null,
                onReschedule: () => onReschedulePressed(followUps[i]),
                onComplete: () => onMarkCompletedPressed(followUps[i]),
                onCancel: () => onCancelFollowUpPressed(followUps[i]),
              ),
            ],
          ],
        );
    }
  }

  static String _buildHeaderSubtitle({
    required int upcomingCount,
    required int overdueCount,
    required int completedCount,
  }) {
    if (upcomingCount == 0 && overdueCount == 0 && completedCount == 0) {
      return 'Schedule calls and keep reminders on track';
    }
    final parts = <String>[
      if (overdueCount > 0) '$overdueCount overdue',
      if (upcomingCount > 0) '$upcomingCount upcoming',
      if (completedCount > 0) '$completedCount completed',
    ];
    return parts.join(' • ');
  }

  static String _formatTimeRemaining(DateTime scheduledAt, DateTime now) {
    final diff = scheduledAt.toUtc().difference(now.toUtc());
    if (diff.inMinutes < 1) {
      return 'due momentarily';
    }
    if (diff.inMinutes < 60) {
      return 'in ${diff.inMinutes}m';
    }
    final hours = diff.inHours;
    if (hours < 24) {
      return hours == 1 ? 'in 1 hr' : 'in $hours hrs';
    }
    final days = diff.inDays;
    return days == 1 ? 'tomorrow' : 'in $days days';
  }
}

class _ReminderBanner extends StatelessWidget {
  const _ReminderBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.foregroundColor,
    required this.backgroundColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color foregroundColor;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: foregroundColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: foregroundColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.slate900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FollowUpItemTile extends StatelessWidget {
  const _FollowUpItemTile({
    required this.followUp,
    required this.now,
    required this.isMutating,
    required this.anyMutating,
    required this.onReschedule,
    required this.onComplete,
    required this.onCancel,
  });

  final FollowUpEntity followUp;
  final DateTime now;
  final bool isMutating;
  final bool anyMutating;
  final VoidCallback onReschedule;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  static final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOverdue = followUp.isOverdueAt(now);
    final trimmedNotes = followUp.notes?.trim();
    final customerName =
        followUp.customer?.companyName?.trim().isNotEmpty == true
        ? '${followUp.lead.fullName} (${followUp.customer!.companyName})'
        : followUp.lead.fullName;

    final (badgeStatus, badgeLabel) = _resolveBadge(isOverdue);

    return Container(
      key: Key('lead-follow-up-item-${followUp.id}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isOverdue ? AppColors.statusOverdueBg : AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOverdue
              ? AppColors.statusOverdue.withValues(alpha: 0.35)
              : AppColors.slate200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CrmStatusBadge(status: badgeStatus, label: badgeLabel),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  _dateTimeFormat.format(followUp.scheduledAt.toLocal()),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isOverdue
                        ? AppColors.statusOverdue
                        : AppColors.slate900,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            customerName,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.slate600,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (trimmedNotes != null && trimmedNotes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              trimmedNotes,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.slate900,
              ),
            ),
          ],
          if (!followUp.status.isTerminal) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (isMutating)
                  const Padding(
                    padding: EdgeInsets.only(right: AppSpacing.sm),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                TextButton(
                  key: Key('follow-up-reschedule-${followUp.id}'),
                  onPressed: anyMutating ? null : onReschedule,
                  child: const Text('Reschedule'),
                ),
                TextButton(
                  key: Key('follow-up-cancel-${followUp.id}'),
                  onPressed: anyMutating ? null : onCancel,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.slate600,
                  ),
                  child: const Text('Cancel'),
                ),
                FilledButton.tonal(
                  key: Key('follow-up-complete-${followUp.id}'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                  ),
                  onPressed: anyMutating ? null : onComplete,
                  child: const Text('Complete'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  (CrmStatusType, String) _resolveBadge(bool isOverdue) {
    if (isOverdue) {
      return (CrmStatusType.overdue, 'Overdue');
    }
    switch (followUp.status) {
      case FollowUpStatus.pending:
        return (CrmStatusType.followUp, 'Upcoming');
      case FollowUpStatus.completed:
        return (CrmStatusType.completed, 'Completed');
      case FollowUpStatus.missed:
        return (CrmStatusType.overdue, 'Missed');
      case FollowUpStatus.cancelled:
        return (CrmStatusType.notInterested, 'Cancelled');
    }
  }
}
