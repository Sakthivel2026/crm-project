import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../widgets/auth_brand_logo.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.softBlueSurface,
              AppColors.white,
              AppColors.softBlueSurface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AuthBrandLogo(size: 84, iconSize: 44),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'CRM',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: AppColors.employeePrimaryDark,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Leads & Calls Management',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.slate900,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Connect • Call • Convert',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.slate600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxxl),
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
