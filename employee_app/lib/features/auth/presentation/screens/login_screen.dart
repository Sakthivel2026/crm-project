import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/domain/entities/user_role.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/form_validators.dart';
import '../../../../core/widgets/widgets.dart';
import '../providers/auth_session_provider.dart';
import '../widgets/auth_brand_logo.dart';
import '../widgets/auth_feedback_banner.dart';
import '../widgets/auth_scaffold.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isAdminLogin = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (ref.read(authSessionProvider).isLoading) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    await ref
        .read(authSessionProvider.notifier)
        .login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          deviceName: 'Android App',
          role: _isAdminLogin ? UserRole.admin : UserRole.employee,
        );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final theme = Theme.of(context);

    return AuthScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AuthBrandLogo(size: 64, iconSize: 34),
          const SizedBox(height: AppSpacing.md),
          Text(
            'CRM',
            style: theme.textTheme.titleLarge?.copyWith(
              color: AppColors.employeePrimaryDark,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Welcome Back',
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Login to your account',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.employeePrimary
                      : Colors.transparent,
                ),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.white
                      : AppColors.slate600,
                ),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: AppColors.slate200),
                ),
              ),
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  label: Text('Admin'),
                  icon: Icon(Icons.admin_panel_settings_outlined),
                ),
                ButtonSegment<bool>(
                  value: false,
                  label: Text('Employee'),
                  icon: Icon(Icons.badge_outlined),
                ),
              ],
              selected: {_isAdminLogin},
              onSelectionChanged: session.isLoading
                  ? null
                  : (selection) =>
                        setState(() => _isAdminLogin = selection.first),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (session.errorMessage != null) ...[
                    AuthFeedbackBanner(
                      message: session.errorMessage!,
                      type: AuthFeedbackType.error,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  AppTextField(
                    controller: _emailController,
                    enabled: !session.isLoading,
                    labelText: 'Email Address',
                    hintText: 'name@company.com',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    onChanged: (_) =>
                        ref.read(authSessionProvider.notifier).clearError(),
                    validator: FormValidators.email,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _passwordController,
                    enabled: !session.isLoading,
                    obscureText: _obscurePassword,
                    labelText: 'Password',
                    prefixIcon: Icons.lock_outline_rounded,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? 'Show password'
                          : 'Hide password',
                      onPressed: session.isLoading
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                    onChanged: (_) =>
                        ref.read(authSessionProvider.notifier).clearError(),
                    validator: FormValidators.requiredPassword,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: session.isLoading
                          ? null
                          : () {
                              ref
                                  .read(authSessionProvider.notifier)
                                  .clearError();
                              context.push(RoutePaths.forgotPassword);
                            },
                      child: const Text('Forgot Password?'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppPrimaryButton(
                    label: 'Login',
                    isLoading: session.isLoading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextButton(
                    onPressed: session.isLoading
                        ? null
                        : () {
                            ref.read(authSessionProvider.notifier).clearError();
                            context.push(RoutePaths.resetPassword);
                          },
                    child: const Text('Have a reset token? Reset Password'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            "Don't have an account? Contact Admin",
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
