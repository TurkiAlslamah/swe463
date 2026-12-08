import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
import 'splash_screen.dart';

/// Frame 04 - Sign In with a KFUPM email and password.
///
/// Mistakes in a field show under that field. Errors from the server
/// (wrong password, no connection) show in a red box above the button.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  bool _submitted = false;

  /// Error message from [AuthProvider.signIn], or null.
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Hides the server error as soon as the user edits a field.
  void _clearError() {
    if (_error != null) setState(() => _error = null);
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
      await auth.signIn(_email.text, _password.text);
      // The router opens Home by itself once the user is signed in.
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not sign in. Try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        // SliverFillRemaining lets the note sit at the bottom of the screen
        // while the whole page can still scroll when the keyboard is open.
        body: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Header(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                    child: AutofillGroup(child: _form(colors, text)),
                  ),
                  const Spacer(),
                  Padding(
                    padding: EdgeInsets.fromLTRB(24, 24, 24, bottom + 20),
                    child: const Center(child: _KfupmOnlyNote()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(AppColors colors, TextTheme text) {
    return Form(
      key: _formKey,
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onChanged: (_) => _clearError(),
            onFieldSubmitted: (_) => _loading ? null : _submit(),
            decoration: InputDecoration(
              hintText: 'Your password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                icon: Icon(_obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: Validators.password,
          ),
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
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Sign in'),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('New to Laqait?',
                    style:
                        text.bodySmall?.copyWith(color: colors.textTertiary)),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            style: OutlinedButton.styleFrom(backgroundColor: colors.surface),
            onPressed: _loading ? null : () => context.push('/sign-up'),
            child: const Text('Create account'),
          ),
        ],
      ),
    );
  }
}

/// Clay panel at the top with the logo and the welcome text.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top;

    return Container(
      padding: EdgeInsets.fromLTRB(24, top + 32, 24, 32),
      decoration: BoxDecoration(
        color: colors.brand,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LaqaitMark(
                size: 40,
                color: colors.onBrand,
                holeColor: colors.brand,
              ),
              const SizedBox(width: 6),
              Text('Laqait',
                  style: text.titleLarge?.copyWith(color: colors.onBrand)),
            ],
          ),
          const SizedBox(height: 20),
          Text('Welcome back',
              style: text.headlineLarge?.copyWith(color: colors.onBrand)),
          const SizedBox(height: 8),
          Text(
            'Sign in with your KFUPM account to post and track reports.',
            style: text.bodyMedium
                ?.copyWith(color: colors.onBrand.withValues(alpha: 0.85)),
          ),
        ],
      ),
    );
  }
}

/// Small pill at the bottom: only university accounts can join.
class _KfupmOnlyNote extends StatelessWidget {
  const _KfupmOnlyNote();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.brandSubtle,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_user_outlined, size: 16, color: colors.textBrand),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Only @kfupm.edu.sa accounts can join',
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: colors.textBrand),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bold label above a text field (also used on Sign Up).
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(label, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// Red box with an error from the server, shown above the main button
/// (also used on Sign Up). Screen readers announce it when it appears.
class AuthErrorBox extends StatelessWidget {
  const AuthErrorBox({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.errorSubtle,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(color: colors.textError.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 20, color: colors.textError),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: colors.textError),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
