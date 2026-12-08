import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../utils/validators.dart';
import 'sign_in_screen.dart';
import 'splash_screen.dart';

/// Frame 05 - Sign Up with name, KFUPM email and password.
///
/// Mistakes in a field show under that field. Errors from the server
/// (email already used, no connection) show in a red box above the button.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  bool _submitted = false;

  /// Error message from [AuthProvider.signUp], or null.
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// Hides the server error as soon as the user edits a field.
  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  /// Back to Sign In (Sign Up is normally opened on top of it).
  void _backToSignIn() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/sign-in');
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    final auth = context.read<AuthProvider>();
    try {
      await auth.signUp(_name.text, _email.text, _password.text);
      // The router opens Home by itself once the account is created.
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not create the account. Try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        // SliverFillRemaining keeps "Already have an account?" at the
        // bottom, and the page still scrolls when the keyboard is open.
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton.outlined(
                        tooltip: 'Back',
                        onPressed: _loading ? null : _backToSignIn,
                        style: IconButton.styleFrom(
                          backgroundColor: colors.surface,
                          side: BorderSide(color: colors.border),
                        ),
                        icon: const Icon(Icons.chevron_left),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: LaqaitMark(
                        size: 44,
                        color: colors.brand,
                        holeColor: colors.canvas,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Create your account', style: text.headlineLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Use your university email. It takes less than a minute.',
                      style: text.bodyMedium
                          ?.copyWith(color: colors.textSecondary),
                    ),
                    const SizedBox(height: 28),
                    AutofillGroup(child: _form()),
                    const SizedBox(height: 24),
                    if (_error != null) ...[
                      AuthErrorBox(message: _error!),
                      const SizedBox(height: 16),
                    ],
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : const Text('Create account'),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'By continuing you agree to meet in public places and '
                      'return items honestly.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Already have an account?',
                              style: text.bodyMedium
                                  ?.copyWith(color: colors.textSecondary)),
                          TextButton(
                            onPressed: _loading ? null : _backToSignIn,
                            child: const Text('Sign in'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthFieldLabel('Full name'),
          TextFormField(
            controller: _name,
            enabled: !_loading,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            onChanged: (_) => _clearError(),
            decoration: const InputDecoration(
              hintText: 'Your name',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: Validators.name,
          ),
          const SizedBox(height: 18),
          const AuthFieldLabel('KFUPM email'),
          TextFormField(
            controller: _email,
            enabled: !_loading,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) => _clearError(),
            decoration: const InputDecoration(
              hintText: 'name@kfupm.edu.sa',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: Validators.kfupmEmail,
          ),
          const SizedBox(height: 18),
          const AuthFieldLabel('Password'),
          TextFormField(
            controller: _password,
            enabled: !_loading,
            obscureText: _obscure,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => _clearError(),
            decoration: InputDecoration(
              hintText: 'At least 6 characters',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                icon: Icon(_obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: Validators.newPassword,
          ),
          const SizedBox(height: 18),
          const AuthFieldLabel('Confirm password'),
          TextFormField(
            controller: _confirm,
            enabled: !_loading,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onChanged: (_) => _clearError(),
            onFieldSubmitted: (_) => _loading ? null : _submit(),
            decoration: const InputDecoration(
              hintText: 'Type the password again',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (v) => Validators.confirmPassword(v, _password.text),
          ),
        ],
      ),
    );
  }
}
