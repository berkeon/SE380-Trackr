import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class AuthScreen extends StatefulWidget {
  final AuthService auth;
  const AuthScreen({super.key, required this.auth});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _hidden = true;
  String? _error;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _action(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = authError(error));
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    await _action(
      () => _register
          ? widget.auth.register(_email.text, _password.text, _name.text)
          : widget.auth.signIn(_email.text, _password.text),
    );
  }

  Future<void> _reset() async {
    if (!_email.text.trim().contains('@')) {
      setState(() => _error = 'Enter your email first.');
      return;
    }
    await _action(() async {
      await widget.auth.resetPassword(_email.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'If an account exists for this email, a reset link has been sent.',
            ),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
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
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Small habits, steady progress.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                if (!auth.configured) ...[
                  const Text(
                    'Use Trackr on this device. Account sign-in will be available after Firebase is connected.',
                  ),
                  const SizedBox(height: 16),
                ] else
                  Form(
                    key: _form,
                    child: AutofillGroup(
                      child: Column(
                        children: [
                          if (_register) ...[
                            TextFormField(
                              controller: _name,
                              maxLength: 60,
                              decoration: const InputDecoration(
                                labelText: 'Name',
                              ),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Enter your name'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Email',
                            ),
                            validator: (v) =>
                                v != null &&
                                    RegExp(
                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                    ).hasMatch(v.trim())
                                ? null
                                : 'Enter a valid email',
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _password,
                            obscureText: _hidden,
                            autocorrect: false,
                            autofillHints: [
                              _register
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            decoration: InputDecoration(
                              labelText: 'Password',
                              suffixIcon: IconButton(
                                tooltip: 'Show or hide password',
                                onPressed: () =>
                                    setState(() => _hidden = !_hidden),
                                icon: Icon(
                                  _hidden
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                              ),
                            ),
                            validator: (v) => v == null || v.isEmpty
                                ? 'Enter a password'
                                : _register && v.length < 8
                                ? 'Use at least 8 characters'
                                : null,
                          ),
                          if (_register) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _confirm,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: 'Confirm password',
                              ),
                              validator: (v) => v != _password.text
                                  ? 'Passwords do not match'
                                  : null,
                            ),
                          ],
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: auth.busy ? null : _submit,
                              child: Text(
                                auth.busy
                                    ? 'Please wait…'
                                    : _register
                                    ? 'Create account'
                                    : 'Sign in',
                              ),
                            ),
                          ),
                          if (!_register)
                            TextButton(
                              onPressed: auth.busy ? null : _reset,
                              child: const Text('Forgot password?'),
                            ),
                          TextButton(
                            onPressed: auth.busy
                                ? null
                                : () => setState(() {
                                    _register = !_register;
                                    _error = null;
                                  }),
                            child: Text(
                              _register
                                  ? 'Already have an account? Sign in'
                                  : 'Create an account',
                            ),
                          ),
                          const Divider(),
                          OutlinedButton.icon(
                            onPressed: auth.busy
                                ? null
                                : () => _action(auth.googleSignIn),
                            icon: const Icon(Icons.account_circle_outlined),
                            label: const Text('Continue with Google'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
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
}
