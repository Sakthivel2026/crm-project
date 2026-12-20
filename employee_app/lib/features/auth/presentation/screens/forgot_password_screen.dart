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

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  String? _successMessage;

  @override
  void dispose() {
    _emailController.dispose();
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

    setState(() => _successMessage = null);

    final message = await ref
        .read(authSessionProvider.notifier)
        .forgotPassword(email: _emailController.text.trim());

    if (!mounted) return;
    if (message != null) {
      setState(() => _successMessage = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final theme = Theme.of(context);

    return AuthScaffold(
      title: 'Forgot Password',
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Forgot Password', style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Enter your registered email address to request a password reset token.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              const AuthFeedbackBanner(
                message: 'Note: Automated email delivery requires a configured backend mail provider. Contact your Admin if you need an issued reset token.',
                type: AuthFeedbackType.info,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (session.errorMessage != null) ...[
                AuthFeedbackBanner(
                  message: session.errorMessage!,
                  type: AuthFeedbackType.error,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (_successMessage != null) ...[
                AuthFeedbackBanner(
                  message: _successMessage!,
                  type: AuthFeedbackType.success,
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
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                onChanged: (_) =>
                    ref.read(authSessionProvider.notifier).clearError(),
                validator: FormValidators.email,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppPrimaryButton(
                label: 'Submit',
                isLoading: session.isLoading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.md),
              AppSecondaryButton(
                label: 'Enter Reset Token',
                onPressed: session.isLoading
                    ? null
                    : () {
                        ref.read(authSessionProvider.notifier).clearError();
                        context.push(RoutePaths.resetPassword);
                      },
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
