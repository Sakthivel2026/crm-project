import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../domain/entities/lead_entity.dart';
import 'lead_badge_helpers.dart';

class LeadListCard extends StatelessWidget {
  const LeadListCard({super.key, required this.lead, this.onTap});

  final LeadEntity lead;
  final VoidCallback? onTap;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'L';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final priorityColor = colorForLeadPriority(lead.priority);
    final company = lead.companyName?.trim();
    final email = lead.email?.trim();
    final assignedName = lead.assignedTo?.fullName.trim();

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
                radius: 20,
                backgroundColor: AppColors.softBlueSurface,
                child: Text(
                  _initials(lead.fullName),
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
                      lead.fullName,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (company != null && company.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        company,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              CrmStatusBadge(status: mapLeadStatusToBadge(lead.status)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            children: [
              _InfoChip(icon: Icons.phone_outlined, text: lead.phone),
              if (email != null && email.isNotEmpty)
                _InfoChip(icon: Icons.email_outlined, text: email),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  '${lead.priority.label} Priority',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: priorityColor,
                    fontSize: 11,
                  ),
                ),
              ),
              if (lead.lastContactedAt != null)
                Text(
                  'Last contact ${DateFormat('MMM d, y').format(lead.lastContactedAt!.toLocal())}',
                  style: theme.textTheme.bodySmall,
                )
              else if (lead.assignedAt != null)
                Text(
                  'Assigned ${DateFormat('MMM d').format(lead.assignedAt!.toLocal())}',
                  style: theme.textTheme.bodySmall,
                ),
              if (assignedName != null && assignedName.isNotEmpty)
                Text('• $assignedName', style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.slate600),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.slate900,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
