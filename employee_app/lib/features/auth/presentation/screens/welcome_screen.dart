import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/widgets.dart';
import '../providers/auth_session_provider.dart';
import '../widgets/auth_brand_logo.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.softBlueSurface, AppColors.white],
            stops: [0.0, 0.55],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight -
                            (AppSpacing.xxl * 2))
                        .clamp(0.0, double.infinity),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const SizedBox(height: AppSpacing.xl),
                          Column(
                            children: [
                              const AuthBrandLogo(size: 88, iconSize: 46),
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
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Welcome to your workspace',
                                style: theme.textTheme.titleLarge,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'Track assigned leads, manage customer calls, schedule follow-ups, and stay on top of daily tasks.',
                                style: theme.textTheme.bodyMedium,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.xl),
                              Text(
                                'Connect • Call • Convert',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: AppColors.employeePrimary,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xxxl),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppPrimaryButton(
                                label: 'Get Started',
                                icon: Icons.arrow_forward_rounded,
                                onPressed: () {
                                  ref
                                      .read(authSessionProvider.notifier)
                                      .clearError();
                                  context.go(RoutePaths.login);
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Sign in with your company-issued CRM account.',
                                style: theme.textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
