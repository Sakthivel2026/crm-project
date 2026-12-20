import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../auth/domain/entities/auth_user.dart';

class EmployeeDashboardHeader extends StatelessWidget {
  const EmployeeDashboardHeader({
    super.key,
    required this.user,
    required this.unreadNotificationsCount,
    required this.onNotificationsTap,
    required this.onProfileTap,
  });

  final AuthUser? user;
  final int unreadNotificationsCount;
  final VoidCallback onNotificationsTap;
  final VoidCallback onProfileTap;

  String _computeInitials(String? fullName) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return 'E';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayName = (user?.fullName.trim().isNotEmpty ?? false)
        ? user!.fullName
        : 'Employee';
    final roleLabel = user?.role.displayName ?? 'Employee';
    final initials = _computeInitials(user?.fullName);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.employeePrimaryDark,
            AppColors.employeeHeaderSurface,
          ],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppRadius.xl + 4),
          bottomRight: Radius.circular(AppRadius.xl + 4),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.handshake_rounded,
                          size: 16,
                          color: AppColors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'CRM',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Employee Dashboard',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.white.withValues(alpha: 0.85),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: onNotificationsTap,
                    icon: Badge(
                      isLabelVisible: unreadNotificationsCount > 0,
                      label: Text('$unreadNotificationsCount'),
                      child: const Icon(
                        Icons.notifications_outlined,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  InkWell(
                    onTap: onProfileTap,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: Tooltip(
                      message: 'Profile',
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: AppColors.white,
                        child: Text(
                          initials,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppColors.employeePrimaryDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Hello, $displayName',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: AppColors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                user != null && user!.email.isNotEmpty
                    ? '$roleLabel • ${user!.email}'
                    : roleLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.white.withValues(alpha: 0.88),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
