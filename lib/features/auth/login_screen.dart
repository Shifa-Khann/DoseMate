import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_components.dart';
import '../../providers/auth_provider.dart';
import 'widgets/auth_decorations.dart';

/// Email and password sign-in screen with "email not confirmed" recovery.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _confirmationSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _confirmationSent = false);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    await context.read<AuthProvider>().signIn(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  Future<void> _resendConfirmation() async {
    final emailError = Validators.email(_emailController.text);
    if (emailError != null) {
      _formKey.currentState?.validate();
      return;
    }
    final ok = await context.read<AuthProvider>().resendConfirmationEmail(
      email: _emailController.text,
    );
    if (!mounted) return;
    if (ok) {
      setState(() => _confirmationSent = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final auth = context.watch<AuthProvider>();
    final error = auth.error;
    final needsConfirmation = error?.code == 'email_not_confirmed';

    final underlineBorder = UnderlineInputBorder(
      borderSide: BorderSide(color: scheme.outlineVariant, width: 1.2),
    );
    final focusedUnderline = UnderlineInputBorder(
      borderSide: BorderSide(color: scheme.primary, width: 2),
    );

    return AuthBackgroundShell(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xl + 16,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: DoctorIllustration(height: 164)),
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.xs + 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Login',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (error != null) ...[
                    AppCard(
                      color: needsConfirmation
                          ? colors.warningContainer
                          : colors.dangerContainer,
                      borderColor: Colors.transparent,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                needsConfirmation
                                    ? Icons.mark_email_unread_outlined
                                    : Icons.error_outline,
                                color: needsConfirmation
                                    ? colors.warning
                                    : colors.danger,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  error.message,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: needsConfirmation
                                        ? colors.warning
                                        : colors.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (needsConfirmation) ...[
                            const SizedBox(height: AppSpacing.sm),
                            OutlinedButton.icon(
                              onPressed: auth.isBusy
                                  ? null
                                  : _resendConfirmation,
                              icon: const Icon(Icons.send_outlined),
                              label: const Text('Resend confirmation email'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (_confirmationSent) ...[
                    AppCard(
                      color: colors.successContainer,
                      borderColor: Colors.transparent,
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: colors.success),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Confirmation email sent. Please check your inbox.',
                              style: TextStyle(color: colors.success),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Email*',
                      filled: false,
                      border: underlineBorder,
                      enabledBorder: underlineBorder,
                      focusedBorder: focusedUnderline,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm + 4,
                      ),
                    ),
                    validator: Validators.email,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      filled: false,
                      border: underlineBorder,
                      enabledBorder: underlineBorder,
                      focusedBorder: focusedUnderline,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm + 4,
                      ),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Show password'
                            : 'Hide password',
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: scheme.onSurfaceVariant,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                    validator: (v) =>
                        Validators.requiredText(v, fieldName: 'your password'),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppPrimaryButton(
                    label: 'Log In',
                    isBusy: auth.isBusy,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: TextButton(
                      onPressed: auth.isBusy
                          ? null
                          : () {
                              auth.clearError();
                              context.push(AppRoutes.forgotPassword);
                            },
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.onSurfaceVariant,
                      ),
                      child: const Text('Forgot Password?'),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Flexible(child: Text("Don't have an account?")),
                      TextButton(
                        onPressed: auth.isBusy
                            ? null
                            : () {
                                auth.clearError();
                                context.go(AppRoutes.signup);
                              },
                        child: const Text('Sign Up'),
                      ),
                    ],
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
