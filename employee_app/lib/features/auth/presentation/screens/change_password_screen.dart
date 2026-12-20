import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/form_validators.dart';
import '../../../../core/widgets/widgets.dart';
import '../providers/auth_session_provider.dart';
import '../widgets/auth_feedback_banner.dart';
import '../widgets/auth_scaffold.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePasswords = true;

  @override
  void dispose() {
    _currentPasswordController.dispose();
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
        .changePassword(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
        );

    if (!mounted) return;
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final theme = Theme.of(context);

    return AuthScaffold(
      title: 'Change Password',
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Update Your Password', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Changing your password will sign you out of all active devices.',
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
                controller: _currentPasswordController,
                enabled: !session.isLoading,
                obscureText: _obscurePasswords,
                labelText: 'Current Password',
                prefixIcon: Icons.lock_outline_rounded,
                suffixIcon: IconButton(
                  onPressed: session.isLoading
                      ? null
                      : () => setState(
                          () => _obscurePasswords = !_obscurePasswords,
                        ),
                  icon: Icon(
                    _obscurePasswords
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
                onChanged: (_) =>
                    ref.read(authSessionProvider.notifier).clearError(),
                validator: (value) => FormValidators.requiredField(
                  value,
                  fieldName: 'Current password',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                controller: _newPasswordController,
                enabled: !session.isLoading,
                obscureText: _obscurePasswords,
                labelText: 'New Password',
                prefixIcon: Icons.key_outlined,
                validator: (value) {
                  final baseError = FormValidators.strongPassword(value);
                  if (baseError != null) return baseError;
                  if (value == _currentPasswordController.text) {
                    return 'New password must differ from current password';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                controller: _confirmPasswordController,
                enabled: !session.isLoading,
                obscureText: _obscurePasswords,
                labelText: 'Confirm New Password',
                prefixIcon: Icons.lock_reset_outlined,
                validator: (value) => FormValidators.confirmPassword(
                  value,
                  _newPasswordController.text,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              AppPrimaryButton(
                label: 'Update Password',
                isLoading: session.isLoading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
