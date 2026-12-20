import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../domain/entities/lead_history_entry.dart';
import '../providers/lead_detail_provider.dart';
import 'lead_badge_helpers.dart';

class LeadHistoryTimeline extends StatelessWidget {
  const LeadHistoryTimeline({
    super.key,
    required this.historyStatus,
    required this.entries,
    required this.hasMore,
    required this.isLoadingMore,
    this.errorMessage,
    this.loadMoreErrorMessage,
    required this.onRetry,
    required this.onLoadMore,
  });

  final LeadHistoryStatus historyStatus;
  final List<LeadHistoryEntry> entries;
  final bool hasMore;
  final bool isLoadingMore;
  final String? errorMessage;
  final String? loadMoreErrorMessage;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                size: 20,
                color: AppColors.employeePrimary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Activity History',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (entries.isNotEmpty)
                Text(
                  '${entries.length}${hasMore ? '+' : ''}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.slate600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _buildBody(context),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (historyStatus) {
      case LeadHistoryStatus.initial:
      case LeadHistoryStatus.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: AppLoadingView(message: 'Loading history...'),
        );
      case LeadHistoryStatus.error:
        return AppErrorView(
          title: 'Unable to load history',
          message: errorMessage ?? 'Please try again.',
          onRetry: onRetry,
        );
      case LeadHistoryStatus.empty:
        return const AppEmptyView(
          icon: Icons.timeline_outlined,
          title: 'No history yet',
          subtitle: 'Status changes and lead updates will appear here.',
        );
      case LeadHistoryStatus.loaded:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < entries.length; i++)
              _TimelineEntryTile(
                entry: entries[i],
                isLast: i == entries.length - 1,
              ),
            if (isLoadingMore)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.md),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
              )
            else if (loadMoreErrorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Column(
                  children: [
                    Text(
                      loadMoreErrorMessage!,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.error),
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: onLoadMore,
                      child: const Text('Retry loading history'),
                    ),
                  ],
                ),
              )
            else if (hasMore)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: AppSecondaryButton(
                  label: 'Load More History',
                  onPressed: onLoadMore,
                ),
              ),
          ],
        );
    }
  }
}

class _TimelineEntryTile extends StatelessWidget {
  const _TimelineEntryTile({required this.entry, required this.isLast});

  final LeadHistoryEntry entry;
  final bool isLast;

  String _formatActionLabel(String action) {
    return action
        .split('_')
        .where((part) => part.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final changedBy = entry.changedBy?.fullName.trim();
    final note = entry.note?.trim();
    final formattedDate = DateFormat('MMM d, y • h:mm a')
        .format(entry.createdAt.toLocal());

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.employeePrimary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.employeePrimaryContainer,
                      width: 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.slate200,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: isLast ? AppSpacing.xs : AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatActionLabel(entry.action),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    changedBy != null && changedBy.isNotEmpty
                        ? '$formattedDate • by $changedBy'
                        : formattedDate,
                    style: theme.textTheme.bodySmall,
                  ),
                  if (entry.previousStatus != null ||
                      entry.newStatus != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (entry.previousStatus != null)
                          CrmStatusBadge(
                            status: mapLeadStatusToBadge(entry.previousStatus!),
                          ),
                        if (entry.previousStatus != null &&
                            entry.newStatus != null)
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: AppColors.slate600,
                          ),
                        if (entry.newStatus != null)
                          CrmStatusBadge(
                            status: mapLeadStatusToBadge(entry.newStatus!),
                          ),
                      ],
                    ),
                  ],
                  if (note != null && note.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.slate50,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Text(
                        note,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.slate900,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
