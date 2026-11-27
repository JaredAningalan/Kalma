import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/memory_service.dart';
import '../services/sound_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool notificationsEnabled = true;
  bool memoryEnabled = false;

  Future<String>? _usernameFuture;
  Future<String>? _phoneNumberFuture;

  User? get _user => AuthService.instance.currentUser;

  bool get _hasPasswordProvider =>
      _user?.providerData.any(
        (provider) => provider.providerId == 'password',
      ) ??
      false;

  bool get _hasGoogleProvider =>
      _user?.providerData.any(
        (provider) => provider.providerId == 'google.com',
      ) ??
      false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadPreferences();
  }

  void _loadProfile() {
    _usernameFuture = AuthService.instance.getUsername();
    _phoneNumberFuture = AuthService.instance.getPhoneNumber();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      if (!mounted) return;

      setState(() {
        notificationsEnabled = prefs.getBool('kalma.notifications') ?? true;
        memoryEnabled = prefs.getBool(MemoryService.enabledKey) ?? false;
      });
    } catch (_) {
      // Keep default values if loading fails.
    }
  }

  Future<void> _savePreference(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {
      _message('Unable to save this preference. Please try again.');
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _testMicrophone() async {
    final sound = SoundService();
    final started = await sound.start();

    if (!started) {
      await sound.dispose();
      _message(
        'Kalma cannot open the microphone. Check its microphone permission '
        'in your phone settings.',
      );
      return;
    }

    if (!mounted) {
      await sound.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MicTestDialog(sound: sound),
    );

    await sound.dispose();
  }

  Future<void> _editProfile() async {
    final username = await AuthService.instance.getUsername();
    final phoneNumber = await AuthService.instance.getPhoneNumber();

    if (!mounted) return;

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialUsername: username,
        initialEmail: _user?.email ?? '',
        initialPhoneNumber: phoneNumber,
      ),
    );

    if (result == null || !mounted) return;

    final newUsername = result['username'] ?? '';
    final newEmail = result['email'] ?? '';
    final newPhone = result['phoneNumber'] ?? '';
    final oldEmail = _user?.email ?? '';

    try {
      await AuthService.instance.updateUsername(newUsername);

      if (newEmail.toLowerCase() != oldEmail.toLowerCase()) {
        await AuthService.instance.requestEmailChange(newEmail);
      }

      // Empty is allowed for older accounts. Only save when a number
      // is provided; this avoids deleting an existing number accidentally.
      if (newPhone.isNotEmpty) {
        final oldPhone = await AuthService.instance.getPhoneNumber();
        if (newPhone != oldPhone) {
          await AuthService.instance.updatePhoneNumber(newPhone);
        }
      }

      if (newEmail.toLowerCase() != oldEmail.toLowerCase()) {
        _message(
          'Profile updated. Check your new email address to verify the change.',
        );
      } else {
        _message('Profile updated successfully.');
      }

      if (mounted) {
        setState(_loadProfile);
      }
    } on FirebaseAuthException {
      _message('We could not update your profile. Please try again.');
    } catch (_) {
      _message('Something went wrong. Please try again.');
    }
  }

  Future<void> _changePassword() async {
    if (!_hasPasswordProvider) {
      _message(
        'This account does not have an email and password sign-in method.',
      );
      return;
    }

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );

    if (result == null || !mounted) return;

    try {
      await AuthService.instance.changePassword(
        currentPassword: result['currentPassword'] ?? '',
        newPassword: result['newPassword'] ?? '',
      );

      _message('Password updated successfully.');
    } on FirebaseAuthException {
      _message(
        'We could not update your password. Check your current password and try again.',
      );
    } catch (_) {
      _message('Something went wrong. Please try again.');
    }
  }

  Future<void> _linkGoogleAccount() async {
    if (_hasGoogleProvider) {
      _message('A Google account is already linked.');
      return;
    }

    try {
      await AuthService.instance.linkGoogleAccount();

      if (!mounted) return;

      setState(() {});
      _message('Google account linked successfully.');
    } on FirebaseAuthException {
      _message(
        'We could not link that Google account. It may already be linked to another account.',
      );
    } catch (_) {
      _message(
        'Google account linking was unsuccessful. Please try again.',
      );
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log Out?'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await AuthService.instance.logout();

        if (!mounted) return;

        AppRouter.instance.go(KPage.welcome);
      } catch (_) {
        _message('Unable to log out. Please try again.');
      }
    }
  }

  Future<void> _deleteAccount() async {
    if (!_hasPasswordProvider) {
      _message(
        'Google-only account deletion is not available yet because Google reauthentication has not been implemented.',
      );
      return;
    }

    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _DeletePasswordDialog(),
    );

    if (password == null || !mounted) return;

    final finalConfirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Are you absolutely sure?'),
        content: const Text(
          'Your Kalma account and its saved profile will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    );

    if (finalConfirm == true && mounted) {
      try {
        await MemoryService.instance.clear();

        await AuthService.instance.deleteAccount(password);

        if (!mounted) return;

        AppRouter.instance.go(KPage.welcome);
      } on FirebaseAuthException {
        _message(
          'We could not delete the account. Please check your password and try again.',
        );
      } catch (_) {
        _message('Account deletion failed. Please try again.');
      }
    }
  }

  void _openPrivacyNotice() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const Text(
          'The Kalma Privacy Policy has not yet been published. '
          'Please check back when the official policy is available.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openSupport() {
    AppRouter.instance.go(KPage.safety);
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final email = _user?.email ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 15),
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 45,
                  backgroundColor: p.ink.withValues(alpha: 0.1),
                  child: Icon(
                    Icons.person_outline,
                    size: 48,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 12),
                FutureBuilder<String>(
                  future: _usernameFuture,
                  builder: (context, snapshot) {
                    final username = snapshot.data ?? '';

                    return Text(
                      username.isEmpty ? 'Your Username' : username,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: p.ink,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  email.isEmpty ? 'your@email.com' : email,
                  style: TextStyle(
                    color: p.ink.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 4),
                FutureBuilder<String>(
                  future: _phoneNumberFuture,
                  builder: (context, snapshot) {
                    final phone = snapshot.data ?? '';

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.phone_android_outlined,
                          size: 14,
                          color: p.ink.withValues(alpha: 0.6),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          phone.isEmpty ? 'Add contact number' : phone,
                          style: TextStyle(
                            color: p.ink.withValues(alpha: 0.6),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          const Text(
            'ACCOUNT',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: const Text('Edit Profile'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _editProfile,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lock_outline),
            title: const Text('Change Password'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _changePassword,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(
              _hasGoogleProvider
                  ? 'Google Account Linked'
                  : 'Link Google Account',
            ),
            subtitle: Text(
              _hasGoogleProvider
                  ? 'Your Google account is connected.'
                  : 'Connect your Google sign-in.',
            ),
            trailing: _hasGoogleProvider
                ? const Icon(Icons.check_circle_outline)
                : const Icon(Icons.chevron_right),
            onTap: _hasGoogleProvider ? null : _linkGoogleAccount,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.delete_outline,
              color: Colors.red,
            ),
            title: const Text(
              'Delete Account',
              style: TextStyle(color: Colors.red),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _deleteAccount,
          ),
          const Divider(height: 30),
          const Text(
            'PREFERENCES',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.notifications_outlined),
            title: const Text('Notifications'),
            subtitle: const Text('Enable or disable app notifications'),
            value: notificationsEnabled,
            onChanged: (value) {
              setState(() {
                notificationsEnabled = value;
              });
              _savePreference('kalma.notifications', value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.psychology_outlined),
            title: const Text('Remember our conversations'),
            subtitle: const Text(
              'Kalma keeps a short memory of your chats on this device. '
              'Turning this off deletes it.',
            ),
            value: memoryEnabled,
            onChanged: (value) async {
              setState(() => memoryEnabled = value);
              try {
                await MemoryService.instance.setEnabled(value);
                _message(
                  value
                      ? 'Kalma will remember your next conversations.'
                      : 'Memory is off and has been cleared.',
                );
              } catch (_) {
                if (mounted) setState(() => memoryEnabled = !value);
                _message('Unable to change this setting. Please try again.');
              }
            },
          ),
          if (memoryEnabled)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text("Clear Kalma's memory"),
              subtitle: const Text('Forget past conversations now'),
              onTap: () async {
                await MemoryService.instance.clear();
                _message('Kalma has forgotten your past conversations.');
              },
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.dark_mode_outlined),
            title: const Text('Dark Mode'),
            subtitle: Text(
              isDark
                  ? 'Dark appearance is enabled.'
                  : 'Light appearance is enabled.',
            ),
            value: isDark,
            onChanged: (_) {
              ThemeController.instance.toggle(context);
            },
          ),
          const Divider(height: 30),
          const Text(
            'SUPPORT',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy Policy'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openPrivacyNotice,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.help_outline),
            title: const Text('Help & Support'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openSupport,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.mic_none_rounded),
            title: const Text('Test microphone'),
            subtitle: const Text('Check that Kalma can hear you'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _testMicrophone,
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Log Out'),
          ),
          const SizedBox(height: 25),
          Center(
            child: Text(
              'Kalma • Your space to breathe',
              style: TextStyle(color: p.mu),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _MicTestDialog extends StatefulWidget {
  final SoundService sound;

  const _MicTestDialog({required this.sound});

  @override
  State<_MicTestDialog> createState() => _MicTestDialogState();
}

class _MicTestDialogState extends State<_MicTestDialog> {
  static const int _totalTenths = 60;

  Timer? _timer;
  int _tick = 0;
  double _level = 0;
  double _peak = 0;

  bool get _done => _tick >= _totalTenths;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        _tick++;
        _level = widget.sound.level;
        if (_level > _peak) _peak = _level;
      });
      if (_tick >= _totalTenths) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final heard = _peak >= 0.12;

    final message = !_done
        ? 'Say a few words out loud…'
        : heard
            ? 'Your microphone works. Kalma can pick up sound.'
            : 'No sound detected. The microphone may be blocked, muted, or '
                'in use by another app or by screen mirroring.';

    return AlertDialog(
      title: const Text('Microphone test'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: _level.clamp(0.0, 1.0).toDouble()),
          const SizedBox(height: 8),
          if (!_done)
            Text('${((_totalTenths - _tick) / 10).ceil()} s left'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_done ? 'Close' : 'Cancel'),
        ),
      ],
    );
  }
}

/// Owns its controllers for the entire lifetime of the Edit Profile dialog.
/// This prevents controllers from being disposed while the route's closing
/// animation is still rebuilding TextFormField widgets.
class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({
    required this.initialUsername,
    required this.initialEmail,
    required this.initialPhoneNumber,
  });

  final String initialUsername;
  final String initialEmail;
  final String initialPhoneNumber;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.initialUsername);
    _emailController = TextEditingController(text: widget.initialEmail);
    _phoneController = TextEditingController(text: widget.initialPhoneNumber);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop(<String, String>{
      'username': _usernameController.text.trim(),
      'email': _emailController.text.trim(),
      'phoneNumber': _phoneController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Profile'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _usernameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) {
                  if (value == null || value.trim().length < 3) {
                    return 'Enter at least 3 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                      .hasMatch(email)) {
                    return 'Enter a valid email address.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                maxLength: 11,
                decoration: const InputDecoration(
                  labelText: 'Contact Number',
                  hintText: '09XXXXXXXXX',
                  prefixIcon: Icon(Icons.phone_android_outlined),
                  counterText: '',
                ),
                validator: (value) {
                  final phone = value?.trim() ?? '';
                  if (phone.isEmpty) return null;
                  if (!RegExp(r'^09\d{9}$').hasMatch(phone)) {
                    return 'Enter an 11-digit number starting with 09.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              const Text(
                'Changing your email requires verifying the new address.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Owns password controllers until the Change Password dialog is removed.
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(<String, String>{
      'currentPassword': _currentController.text,
      'newPassword': _newController.text,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change Password'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _currentController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current Password',
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your current password.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _newController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New Password',
                ),
                validator: (value) => value == null || value.length < 8
                    ? 'Use at least 8 characters.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm New Password',
                ),
                validator: (value) => value != _newController.text
                    ? 'Passwords do not match.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Update'),
        ),
      ],
    );
  }
}

/// Owns the password controller until the Delete Account dialog is removed.
class _DeletePasswordDialog extends StatefulWidget {
  const _DeletePasswordDialog();

  @override
  State<_DeletePasswordDialog> createState() => _DeletePasswordDialogState();
}

class _DeletePasswordDialogState extends State<_DeletePasswordDialog> {
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete Account'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Enter your current password to confirm account deletion.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Current Password',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.of(context).pop(_passwordController.text),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}