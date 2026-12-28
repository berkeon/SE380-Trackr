// Built with AI help: the sign-in and registration screen.
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/messages.dart';

/// First screen: sign in, create an account, or continue without one.
class AuthScreen extends StatefulWidget {
  final AuthService auth;
  const AuthScreen({super.key, required this.auth});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _registering = false; // The same form is used for sign in and register.
  bool _passwordHidden = true;
  String? _error;
  AuthService get auth => widget.auth;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  // ---- What the buttons do ----

  /// Runs an account action and shows its error on the screen, if any. After a
  /// successful sign-in HabitApp opens the next screen by itself.
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = authError(error));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(
      () => _registering
          ? auth.register(_email.text, _password.text, _name.text)
          : auth.signIn(_email.text, _password.text),
    );
  }

  Future<void> _resetPassword() async {
    if (!_email.text.trim().contains('@')) {
      setState(() => _error = 'Enter your email first.');
      return;
    }
    await _run(() async {
      await auth.resetPassword(_email.text);
      if (!mounted) return;
      showMessage(
        context,
        'If an account exists for this email, a reset link has been sent.',
      );
    });
  }

  void _switchForm() => setState(() {
    _registering = !_registering;
    _error = null;
  });

  // ---- What is on the screen ----

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                const Icon(Icons.track_changes, size: 64),
                const SizedBox(height: 16),
                Text(
                  'Trackr',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Small habits, steady progress.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                if (auth.configured)
                  _accountForm()
                else ...[
                  const Text(
                    'Use Trackr on this device. Account sign-in will be available after Firebase is connected.',
                  ),
                  const SizedBox(height: 16),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                TextButton(
                  onPressed: auth.busy ? null : auth.continueLocally,
                  child: const Text('Continue on this device'),
                ),
                const Text(
                  'Local habits stay on this device and are separate from account data.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountForm() => Form(
    key: _formKey,
    child: AutofillGroup(
      child: Column(
        children: [
          if (_registering) ...[_nameField(), const SizedBox(height: 12)],
          _emailField(),
          const SizedBox(height: 12),
          _passwordField(),
          if (_registering) ...[const SizedBox(height: 12), _confirmField()],
          const SizedBox(height: 24),
          ..._buttons(),
        ],
      ),
    ),
  );

  Widget _nameField() => TextFormField(
    controller: _name,
    maxLength: 60,
    decoration: const InputDecoration(labelText: 'Name'),
    validator: (text) =>
        text == null || text.trim().isEmpty ? 'Enter your name' : null,
  );

  Widget _emailField() => TextFormField(
    controller: _email,
    keyboardType: TextInputType.emailAddress,
    autofillHints: const [AutofillHints.email],
    decoration: const InputDecoration(labelText: 'Email'),
    validator: (text) => text != null && _emailPattern.hasMatch(text.trim())
        ? null
        : 'Enter a valid email',
  );

  Widget _passwordField() => TextFormField(
    controller: _password,
    obscureText: _passwordHidden,
    autocorrect: false,
    autofillHints: [
      _registering ? AutofillHints.newPassword : AutofillHints.password,
    ],
    decoration: InputDecoration(
      labelText: 'Password',
      suffixIcon: IconButton(
        tooltip: 'Show or hide password',
        onPressed: () => setState(() => _passwordHidden = !_passwordHidden),
        icon: Icon(_passwordHidden ? Icons.visibility : Icons.visibility_off),
      ),
    ),
    validator: (text) {
      if (text == null || text.isEmpty) return 'Enter a password';
      if (_registering && text.length < 8) return 'Use at least 8 characters';
      return null;
    },
  );

  Widget _confirmField() => TextFormField(
    controller: _confirm,
    obscureText: true,
    decoration: const InputDecoration(labelText: 'Confirm password'),
    validator: (text) =>
        text != _password.text ? 'Passwords do not match' : null,
  );

  /// All buttons are off while an account action is running.
  List<Widget> _buttons() {
    final busy = auth.busy;
    final submitLabel = _registering ? 'Create account' : 'Sign in';
    return [
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : _submit,
          child: Text(busy ? 'Please wait…' : submitLabel),
        ),
      ),
      if (!_registering)
        TextButton(
          onPressed: busy ? null : _resetPassword,
          child: const Text('Forgot password?'),
        ),
      TextButton(
        onPressed: busy ? null : _switchForm,
        child: Text(
          _registering
              ? 'Already have an account? Sign in'
              : 'Create an account',
        ),
      ),
      const Divider(),
      OutlinedButton.icon(
        onPressed: busy ? null : () => _run(auth.googleSignIn),
        icon: const Icon(Icons.account_circle_outlined),
        label: const Text('Continue with Google'),
      ),
    ];
  }
}
