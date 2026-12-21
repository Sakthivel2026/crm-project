import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../../calls/domain/entities/call_outcome.dart';
import '../../../follow_ups/domain/entities/follow_up_entity.dart';
import '../../../follow_ups/domain/entities/follow_up_status.dart';
import '../../../follow_ups/presentation/widgets/lead_follow_ups_card.dart';
import '../../../follow_ups/presentation/widgets/schedule_follow_up_sheet.dart';
import '../../domain/entities/lead_entity.dart';
import '../providers/lead_detail_provider.dart';
import '../widgets/lead_badge_helpers.dart';
import '../widgets/lead_call_interaction_card.dart';
import '../widgets/lead_history_timeline.dart';
import '../widgets/lead_update_card.dart';
import '../widgets/record_call_sheet.dart';

class EmployeeLeadDetailScreen extends ConsumerStatefulWidget {
  const EmployeeLeadDetailScreen({super.key, required this.leadId});

  final String leadId;

  @override
  ConsumerState<EmployeeLeadDetailScreen> createState() =>
      _EmployeeLeadDetailScreenState();
}

class _EmployeeLeadDetailScreenState
    extends ConsumerState<EmployeeLeadDetailScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(leadDetailProvider(widget.leadId).notifier).loadInitial();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) {
      return;
    }
    // The user may have just returned from the native dialer. Refresh the
    // latest call card quietly; the post-dial prompt is driven by provider
    // state and remains visible until the outcome is recorded.
    ref.read(leadDetailProvider(widget.leadId).notifier).loadLatestCall();
  }

  @override
  void didUpdateWidget(covariant EmployeeLeadDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leadId != widget.leadId) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(leadDetailProvider(widget.leadId).notifier).loadInitial();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(leadDetailProvider(widget.leadId));
    final notifier = ref.read(leadDetailProvider(widget.leadId).notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lead Details'),
        actions: [
          IconButton(
            tooltip: 'Refresh Lead Details',
            onPressed: state.detailStatus == LeadDetailStatus.loading
                ? null
                : () => notifier.refreshAll(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(child: _buildBody(context, state, notifier)),
    );
  }

  Future<void> _handleCallPressed(LeadDetailNotifier notifier) async {
    final result = await notifier.launchDialer();
    if (!mounted || result.isSuccess) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(result.message ?? 'Unable to open phone dialer.'),
        backgroundColor: AppColors.error,
      ),
    );
  }

  Future<void> _handleRecordOutcomePressed(
    LeadDetailNotifier notifier,
    LeadEntity lead,
  ) async {
    notifier.clearRecordCallError();
    final created = await showRecordCallSheet(
      context: context,
      leadId: widget.leadId,
      leadName: lead.fullName,
      phoneNumber: lead.phone,
    );

    if (!mounted || created == null) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          'Call outcome (${created.outcome.label}) recorded successfully.',
        ),
        backgroundColor: AppColors.success,
      ),
    );

    if (created.outcome == CallOutcome.callbackRequested && mounted) {
      final wantsFollowUp = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Schedule Follow-up?'),
          content: const Text(
            'This call was marked as Call Back Later. '
            'Schedule a follow-up reminder for this lead?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Not Now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Schedule'),
            ),
          ],
        ),
      );

      if (wantsFollowUp == true && mounted) {
        await _handleScheduleFollowUpPressed(
          notifier,
          lead,
          callLogId: created.id,
        );
      }
    }
  }

  Future<void> _handleScheduleFollowUpPressed(
    LeadDetailNotifier notifier,
    LeadEntity lead, {
    FollowUpEntity? existingFollowUp,
    String? callLogId,
  }) async {
    notifier.clearFollowUpMutationError();
    final saved = await showScheduleFollowUpSheet(
      context: context,
      leadId: widget.leadId,
      leadName: lead.fullName,
      existingFollowUp: existingFollowUp,
      callLogId: callLogId,
    );

    if (!mounted || saved == null) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          existingFollowUp != null
              ? 'Follow-up rescheduled successfully.'
              : 'Follow-up scheduled successfully.',
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<void> _handleUpdateFollowUpStatus(
    LeadDetailNotifier notifier,
    FollowUpEntity followUp,
    FollowUpStatus nextStatus,
  ) async {
    final updated = await notifier.updateFollowUpStatus(
      followUpId: followUp.id,
      status: nextStatus,
    );

    if (!mounted || updated == null) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          nextStatus == FollowUpStatus.completed
              ? 'Follow-up marked as completed.'
              : 'Follow-up status updated to ${nextStatus.label}.',
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    LeadDetailState state,
    LeadDetailNotifier notifier,
  ) {
    switch (state.detailStatus) {
      case LeadDetailStatus.initial:
      case LeadDetailStatus.loading:
        return const AppLoadingView(message: 'Loading lead details...');
      case LeadDetailStatus.error:
        return AppErrorView(
          title: 'Unable to load lead details',
          message: state.detailErrorMessage ?? 'Please try again.',
          onRetry: () => notifier.loadDetail(force: true),
        );
      case LeadDetailStatus.loaded:
        final lead = state.lead!;
        return RefreshIndicator(
          onRefresh: () => notifier.refreshAll(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LeadHeaderCard(lead: lead),
                const SizedBox(height: AppSpacing.md),
                LeadCallInteractionCard(
                  phoneNumber: lead.phone,
                  latestCallStatus: state.latestCallStatus,
                  latestCall: state.latestCall,
                  latestCallErrorMessage: state.latestCallErrorMessage,
                  hasDialedRecently: state.hasDialedRecently,
                  dialerErrorMessage: state.dialerErrorMessage,
                  onCallPressed: () => _handleCallPressed(notifier),
                  onRecordOutcomePressed: () =>
                      _handleRecordOutcomePressed(notifier, lead),
                  onRetryLatestCall: () => notifier.loadLatestCall(force: true),
                  onDismissDialerError: notifier.clearDialerError,
                  onDismissPostDialPrompt: notifier.dismissPostDialPrompt,
                ),
                const SizedBox(height: AppSpacing.md),
                LeadFollowUpsCard(
                  followUpsStatus: state.followUpsStatus,
                  followUps: state.followUps,
                  followUpsErrorMessage: state.followUpsErrorMessage,
                  mutationErrorMessage: state.followUpMutationErrorMessage,
                  mutatingFollowUpId: state.mutatingFollowUpId,
                  onSchedulePressed: () =>
                      _handleScheduleFollowUpPressed(notifier, lead),
                  onReschedulePressed: (followUp) =>
                      _handleScheduleFollowUpPressed(
                        notifier,
                        lead,
                        existingFollowUp: followUp,
                      ),
                  onMarkCompletedPressed: (followUp) =>
                      _handleUpdateFollowUpStatus(
                        notifier,
                        followUp,
                        FollowUpStatus.completed,
                      ),
                  onCancelFollowUpPressed: (followUp) =>
                      _handleUpdateFollowUpStatus(
                        notifier,
                        followUp,
                        FollowUpStatus.cancelled,
                      ),
                  onRetry: () => notifier.loadFollowUps(force: true),
                  onDismissMutationError: notifier.clearFollowUpMutationError,
                ),
                const SizedBox(height: AppSpacing.md),
                _LeadInfoCard(lead: lead),
                const SizedBox(height: AppSpacing.md),
                _LeadActivitySummaryCard(lead: lead),
                const SizedBox(height: AppSpacing.md),
                LeadUpdateCard(
                  lead: lead,
                  isUpdating: state.isUpdating,
                  errorMessage: state.updateErrorMessage,
                  onClearError: notifier.clearUpdateError,
                  onSave:
                      ({
                        required status,
                        required priority,
                        required notesInput,
                      }) {
                        return notifier.updateLead(
                          status: status,
                          priority: priority,
                          notesInput: notesInput,
                        );
                      },
                ),
                const SizedBox(height: AppSpacing.md),
                LeadHistoryTimeline(
                  historyStatus: state.historyStatus,
                  entries: state.history,
                  hasMore: state.hasMoreHistory,
                  isLoadingMore: state.isLoadingMoreHistory,
                  errorMessage: state.historyErrorMessage,
                  loadMoreErrorMessage: state.loadMoreHistoryErrorMessage,
                  onRetry: () => notifier.loadHistory(force: true),
                  onLoadMore: () => notifier.loadMoreHistory(),
                ),
              ],
            ),
          ),
        );
    }
  }
}

class _LeadHeaderCard extends StatelessWidget {
  const _LeadHeaderCard({required this.lead});

  final LeadEntity lead;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'L';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final company = lead.companyName?.trim();
    final source = lead.source?.trim();
    final priorityColor = colorForLeadPriority(lead.priority);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.softBlueSurface,
                child: Text(
                  _initials(lead.fullName),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.employeePrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lead.fullName, style: theme.textTheme.titleLarge),
                    if (company != null && company.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(company, style: theme.textTheme.bodyMedium),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              CrmStatusBadge(status: mapLeadStatusToBadge(lead.status)),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  '${lead.priority.label} Priority',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: priorityColor,
                  ),
                ),
              ),
              if (source != null && source.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.slate100,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    'Source: $source',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.slate600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LeadInfoCard extends StatelessWidget {
  const _LeadInfoCard({required this.lead});

  final LeadEntity lead;

  String _formatDate(DateTime date) {
    return DateFormat('MMM d, y • h:mm a').format(date.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = lead.email?.trim();
    final assignedEmployee = lead.assignedTo?.fullName.trim();
    final customerCity = lead.customer?.city?.trim();

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Contact & Assignment', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          _DetailRow(
            icon: Icons.phone_outlined,
            label: 'Phone',
            value: lead.phone,
          ),
          _DetailRow(
            icon: Icons.email_outlined,
            label: 'Email',
            value: (email != null && email.isNotEmpty) ? email : 'Not provided',
          ),
          if (customerCity != null && customerCity.isNotEmpty)
            _DetailRow(
              icon: Icons.location_on_outlined,
              label: 'City',
              value: customerCity,
            ),
          _DetailRow(
            icon: Icons.badge_outlined,
            label: 'Assigned To',
            value: (assignedEmployee != null && assignedEmployee.isNotEmpty)
                ? assignedEmployee
                : 'Unassigned',
          ),
          _DetailRow(
            icon: Icons.event_available_outlined,
            label: 'Assigned Date',
            value: lead.assignedAt != null
                ? _formatDate(lead.assignedAt!)
                : 'Not assigned',
          ),
          _DetailRow(
            icon: Icons.call_made_outlined,
            label: 'Last Contacted',
            value: lead.lastContactedAt != null
                ? _formatDate(lead.lastContactedAt!)
                : 'Not contacted yet',
          ),
          _DetailRow(
            icon: Icons.calendar_today_outlined,
            label: 'Created Date',
            value: _formatDate(lead.createdAt),
            isLast: true,
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: AppColors.slate600),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 112,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.slate900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeadActivitySummaryCard extends StatelessWidget {
  const _LeadActivitySummaryCard({required this.lead});

  final LeadEntity lead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = lead.summary;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Activity Summary', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _SummaryCountItem(
                label: 'Calls',
                count: summary.callLogsCount,
                color: AppColors.statusCalled,
              ),
              const SizedBox(width: AppSpacing.sm),
              _SummaryCountItem(
                label: 'Follow-ups',
                count: summary.followUpsCount,
                color: AppColors.statusFollowUp,
              ),
              const SizedBox(width: AppSpacing.sm),
              _SummaryCountItem(
                label: 'Tasks',
                count: summary.tasksCount,
                color: AppColors.statusCompleted,
              ),
              const SizedBox(width: AppSpacing.sm),
              _SummaryCountItem(
                label: 'History',
                count: summary.historyCount,
                color: AppColors.employeePrimary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryCountItem extends StatelessWidget {
  const _SummaryCountItem({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: theme.textTheme.titleLarge?.copyWith(color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
