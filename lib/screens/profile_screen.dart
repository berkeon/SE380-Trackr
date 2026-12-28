import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../state/app_settings.dart';
import '../state/habit_store.dart';
import '../widgets/messages.dart';

/// Third tab: account, sync status, theme and reminders.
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
  AuthService get auth => widget.auth;
  HabitStore get store => widget.store;

  // ---- What the buttons do ----

  /// Built with AI help: runs an account action and shows the result.
  Future<void> _run(Future<void> Function() action, {String? success}) async {
    try {
      await action();
      if (mounted && success != null) showMessage(context, success);
    } catch (error) {
      if (mounted) showMessage(context, authError(error));
    }
  }

  /// Built with AI help: checks sync and confirms sign-out.
  Future<void> _signOut() async {
    if (store.pendingWrites) {
      showMessage(
        context,
        'Changes are waiting to sync. Connect to the internet and wait before signing out.',
      );
      return;
    }
    final confirmed = await confirm(
      context,
      title: 'Sign out?',
      text:
          'Your account habits will be hidden on this device until you sign in again.',
      action: 'Sign out',
    );
    if (confirmed && mounted) await _run(auth.signOut);
  }

  /// Saves the selected theme and shows any error.
  Future<void> _setTheme(ThemeMode? mode) async {
    if (mode == null) return;
    try {
      await widget.settings.setTheme(mode);
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not save appearance. Please try again.');
    }
  }

  // ---- What is on the screen ----

  /// Shows the profile and appearance settings.
  @override
  Widget build(BuildContext context) {
    final user = auth.user; // Null in guest mode.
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
          if (user == null)
            ..._guestSection()
          else ...[
            _syncStatus(),
            if (user.providerData.any((p) => p.providerId == 'password'))
              ..._emailSection(user),
          ],
          const Divider(height: 32),
          _themePicker(),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Habit reminders'),
            subtitle: const Text('Set a time when adding or editing a habit.'),
            trailing: IconButton(
              tooltip: 'Retry reminder scheduling',
              onPressed: store.refreshReminders,
              icon: const Icon(Icons.refresh),
            ),
          ),
          if (user != null)
            OutlinedButton.icon(
              onPressed: auth.busy ? null : _signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          const SizedBox(height: 24),
          const Text('Trackr · SE380', textAlign: TextAlign.center),
        ],
      ),
    );
  }

  /// Built with AI help: shows guest and sign-in options.
  List<Widget> _guestSection() => [
    const Text(
      'Local habits are kept separately when you sign in. They remain available in local mode.',
    ),
    if (auth.configured)
      FilledButton(
        onPressed: auth.openSignIn,
        child: const Text('Sign in or create account'),
      )
    else
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Firebase setup is required for account sign-in and cloud sync.',
        ),
      ),
  ];

  /// Built with AI help: shows the cloud sync status.
  Widget _syncStatus() => ListTile(
    leading: const Icon(Icons.cloud_outlined),
    title: Text(
      store.pendingWrites
          ? 'Waiting to sync changes'
          : store.fromCache
          ? 'Showing cached data'
          : 'Cloud is up to date',
    ),
    subtitle: const Text(
      'Only your signed-in account can access your cloud habits.',
    ),
  );

  /// Built with AI help: shows email account actions.
  List<Widget> _emailSection(User user) {
    final verified = user.emailVerified;
    final busy = auth.busy;
    return [
      ListTile(
        leading: Icon(
          verified ? Icons.verified_outlined : Icons.mark_email_unread_outlined,
        ),
        title: Text(verified ? 'Email verified' : 'Email not verified'),
      ),
      if (!verified)
        Wrap(
          children: [
            TextButton(
              onPressed: busy
                  ? null
                  : () => _run(
                      auth.verifyEmail,
                      success: 'Verification email sent.',
                    ),
              child: const Text('Send verification email'),
            ),
            TextButton(
              onPressed: busy ? null : () => _run(auth.refreshUser),
              child: const Text('Check verification'),
            ),
          ],
        ),
      TextButton(
        onPressed: busy
            ? null
            : () => _run(
                () => auth.resetPassword(user.email!),
                success: 'Password reset email requested.',
              ),
        child: const Text('Reset password'),
      ),
    ];
  }

  /// Shows the System, Light, and Dark choices.
  Widget _themePicker() => DropdownButtonFormField<ThemeMode>(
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
    onChanged: _setTheme,
  );
}
