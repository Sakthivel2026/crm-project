import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../domain/entities/recent_lead_summary.dart';

class RecentLeadsSection extends StatelessWidget {
  const RecentLeadsSection({
    super.key,
    required this.leads,
    required this.onViewAllTap,
    required this.onLeadTap,
  });

  final List<RecentLeadSummary> leads;
  final VoidCallback onViewAllTap;
  final ValueChanged<RecentLeadSummary> onLeadTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Recent Leads', style: theme.textTheme.titleLarge),
            ),
            TextButton(
              onPressed: onViewAllTap,
              child: const Text('View All →'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (leads.isEmpty)
          const AppCard(
            child: AppEmptyView(
              icon: Icons.people_outline_rounded,
              title: 'No recent leads',
              subtitle: 'Assigned leads will appear here once available.',
            ),
          )
        else
          Column(
            children: [
              for (var i = 0; i < leads.length; i++) ...[
                _RecentLeadCard(
                  lead: leads[i],
                  onTap: () => onLeadTap(leads[i]),
                ),
                if (i < leads.length - 1) const SizedBox(height: AppSpacing.md),
              ],
            ],
          ),
      ],
    );
  }
}

class _RecentLeadCard extends StatelessWidget {
  const _RecentLeadCard({required this.lead, required this.onTap});

  final RecentLeadSummary lead;
  final VoidCallback onTap;

  Color _priorityColor(LeadPriority priority) {
    switch (priority) {
      case LeadPriority.low:
        return AppColors.slate600;
      case LeadPriority.medium:
        return AppColors.info;
      case LeadPriority.high:
        return AppColors.statusPending;
      case LeadPriority.urgent:
        return AppColors.statusOverdue;
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'L';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final priorityColor = _priorityColor(lead.priority);
    final assignedDate = lead.assignedAt != null
        ? DateFormat('dd MMM').format(lead.assignedAt!)
        : null;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: AppColors.softBlueSurface,
                child: Text(
                  _initials(lead.customerName),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppColors.employeePrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lead.customerName,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (lead.companyName != null &&
                        lead.companyName!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        lead.companyName!,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (lead.phoneNumber != null &&
                        lead.phoneNumber!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.phone_outlined,
                            size: 14,
                            color: AppColors.slate600,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              lead.phoneNumber!,
                              style: theme.textTheme.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              CrmStatusBadge(status: lead.status),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'Priority: ${lead.priority.label}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: priorityColor,
                    fontSize: 11,
                  ),
                ),
              ),
              const Spacer(),
              if (assignedDate != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 13,
                      color: AppColors.slate400,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Assigned $assignedDate',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
