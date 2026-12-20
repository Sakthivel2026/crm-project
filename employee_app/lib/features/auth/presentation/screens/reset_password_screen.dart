import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/form_validators.dart';
import '../../../../core/widgets/widgets.dart';
import '../providers/auth_session_provider.dart';
import '../widgets/auth_feedback_banner.dart';
import '../widgets/auth_scaffold.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tokenController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _tokenController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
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

    final message = await ref
        .read(authSessionProvider.notifier)
        .resetPassword(
          token: _tokenController.text.trim(),
          newPassword: _newPasswordController.text,
        );

    if (!mounted) return;
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      context.go(RoutePaths.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final theme = Theme.of(context);

    return AuthScaffold(
      title: 'Reset Password',
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Reset Password', style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Enter your reset token and choose a strong new password (at least 8 characters, 1 uppercase letter, and 1 special character).',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xl),
              if (session.errorMessage != null) ...[
                AuthFeedbackBanner(
                  message: session.errorMessage!,
                  type: AuthFeedbackType.error,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              AppTextField(
                controller: _tokenController,
                enabled: !session.isLoading,
                labelText: 'Reset Token',
                prefixIcon: Icons.vpn_key_outlined,
                textInputAction: TextInputAction.next,
                onChanged: (_) =>
                    ref.read(authSessionProvider.notifier).clearError(),
                validator: (value) => FormValidators.requiredField(
                  value,
                  fieldName: 'Reset token',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                controller: _newPasswordController,
                enabled: !session.isLoading,
                obscureText: _obscureNewPassword,
                labelText: 'New Password',
                prefixIcon: Icons.lock_outline_rounded,
                textInputAction: TextInputAction.next,
                suffixIcon: IconButton(
                  tooltip: _obscureNewPassword
                      ? 'Show new password'
                      : 'Hide new password',
                  onPressed: session.isLoading
                      ? null
                      : () => setState(
                          () => _obscureNewPassword = !_obscureNewPassword,
                        ),
                  icon: Icon(
                    _obscureNewPassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
                onChanged: (_) =>
                    ref.read(authSessionProvider.notifier).clearError(),
                validator: FormValidators.strongPassword,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                controller: _confirmPasswordController,
                enabled: !session.isLoading,
                obscureText: _obscureConfirmPassword,
                labelText: 'Confirm Password',
                prefixIcon: Icons.lock_reset_outlined,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                suffixIcon: IconButton(
                  tooltip: _obscureConfirmPassword
                      ? 'Show confirm password'
                      : 'Hide confirm password',
                  onPressed: session.isLoading
                      ? null
                      : () => setState(
                          () => _obscureConfirmPassword =
                              !_obscureConfirmPassword,
                        ),
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
                validator: (value) => FormValidators.confirmPassword(
                  value,
                  _newPasswordController.text,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              AppPrimaryButton(
                label: 'Reset Password',
                isLoading: session.isLoading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: session.isLoading
                    ? null
                    : () {
                        ref.read(authSessionProvider.notifier).clearError();
                        context.go(RoutePaths.login);
                      },
                child: const Text('Back to Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
