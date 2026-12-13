import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../state/app_settings.dart';
import '../state/habit_store.dart';

class ProfileScreen extends StatefulWidget {
  final AuthService auth;
  final AppSettings settings;
  final HabitStore store;
  const ProfileScreen({
    super.key,
    required this.auth,
    required this.settings,
    required this.store,
  });
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> _action(
    Future<void> Function() action, [
    String? success,
  ]) async {
    try {
      await action();
      if (mounted && success != null) _message(success);
    } catch (error) {
      if (mounted) _message(authError(error));
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _signOut() async {
    if (widget.store.pendingWrites) {
      _message(
        'Changes are waiting to sync. Connect to the internet and wait before signing out.',
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Your account habits will be hidden on this device until you sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _action(widget.auth.signOut);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const CircleAvatar(
            radius: 36,
            child: Icon(Icons.person_outline, size: 40),
          ),
          const SizedBox(height: 16),
          Text(
            user?.displayName ?? 'Local profile',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            user?.email ?? 'Habits are stored on this device',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          if (user != null) ...[
            ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: Text(
                widget.store.pendingWrites
                    ? 'Waiting to sync changes'
                    : widget.store.fromCache
                    ? 'Showing cached data'
                    : 'Cloud is up to date',
              ),
              subtitle: const Text(
                'Only your signed-in account can access your cloud habits.',
              ),
            ),
            if (user.providerData.any((p) => p.providerId == 'password')) ...[
              ListTile(
                leading: Icon(
                  user.emailVerified
                      ? Icons.verified_outlined
                      : Icons.mark_email_unread_outlined,
                ),
                title: Text(
                  user.emailVerified ? 'Email verified' : 'Email not verified',
                ),
              ),
              if (!user.emailVerified)
                Wrap(
                  children: [
                    TextButton(
                      onPressed: widget.auth.busy
                          ? null
                          : () => _action(
                              widget.auth.verifyEmail,
                              'Verification email sent.',
                            ),
                      child: const Text('Send verification email'),
                    ),
                    TextButton(
                      onPressed: widget.auth.busy
                          ? null
                          : () => _action(widget.auth.refreshUser),
                      child: const Text('Check verification'),
                    ),
                  ],
                ),
              TextButton(
                onPressed: widget.auth.busy
                    ? null
                    : () => _action(
                        () => widget.auth.resetPassword(user.email!),
                        'Password reset email requested.',
                      ),
                child: const Text('Reset password'),
              ),
            ],
          ] else ...[
            const Text(
              'Local habits are kept separately when you sign in. They remain available in local mode.',
            ),
            if (widget.auth.configured)
              FilledButton(
                onPressed: widget.auth.openSignIn,
                child: const Text('Sign in or create account'),
              )
            else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Firebase setup is required for account sign-in and cloud sync.',
                ),
              ),
          ],
          const Divider(height: 32),
          DropdownButtonFormField<ThemeMode>(
            initialValue: widget.settings.mode,
            decoration: const InputDecoration(
              labelText: 'Appearance',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
              DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
              DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
            ],
            onChanged: (value) async {
              if (value == null) return;
              try {
                await widget.settings.setTheme(value);
              } catch (_) {
                if (mounted) {
                  _message('Could not save appearance. Please try again.');
                }
              }
            },
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Habit reminders'),
            subtitle: const Text('Set a time when adding or editing a habit.'),
            trailing: IconButton(
              tooltip: 'Retry reminder scheduling',
              onPressed: widget.store.refreshReminders,
              icon: const Icon(Icons.refresh),
            ),
          ),
          if (user != null)
            OutlinedButton.icon(
              onPressed: widget.auth.busy ? null : _signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          const SizedBox(height: 24),
          const Text('Trackr · SE380', textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
