import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/memory_service.dart';
import '../services/notification_service.dart';
import '../services/sound_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Design tokens (local to this page)
// ─────────────────────────────────────────────────────────────────────────────

/// Spacing rhythm: 4 / 8 / 12 / 16 / 24.
const double _s1 = 4, _s2 = 8, _s3 = 12, _s4 = 16, _s6 = 24;

/// Minimum touch target (Material 48dp).
const double _minTap = 48;

/// Readable measure on tablets / landscape.
const double _maxW = 560;

bool _reduceMotion(BuildContext c) => MediaQuery.disableAnimationsOf(c);

Duration _dur(BuildContext c, [int ms = 200]) =>
    _reduceMotion(c) ? Duration.zero : Duration(milliseconds: ms);

String _initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

Future<T?> _showSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: KPalette.of(context).sf,
    builder: (_) => child,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
//
//   • Profile header   → avatar, name, contact, one Edit action
//   • Grouped cards    → Reminders · Privacy · Appearance · Account · Support
//   • Log out          → clear secondary action
//   • Delete account   → quiet, last, behind a password sheet
// ─────────────────────────────────────────────────────────────────────────────

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool notificationsEnabled = false;
  bool morningEnabled = true;
  bool checkInEnabled = true;
  bool nightEnabled = true;

  int morningTime = 300;
  int checkInTime = 840;
  int nightTime = 1080;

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
        notificationsEnabled = prefs.getBool('kalma.notifications') ?? false;

        morningEnabled = prefs.getBool('kalma.notifications.morning') ?? true;

        checkInEnabled = prefs.getBool('kalma.notifications.checkin') ?? true;

        nightEnabled = prefs.getBool('kalma.notifications.night') ?? true;

        morningTime = prefs.getInt('kalma.notifications.morning.time') ?? 300;

        checkInTime = prefs.getInt('kalma.notifications.checkin.time') ?? 840;

        nightTime = prefs.getInt('kalma.notifications.night.time') ?? 1080;

        memoryEnabled = prefs.getBool(MemoryService.enabledKey) ?? false;
      });

      if (notificationsEnabled) {
        await _syncNotifications();
      }
    } catch (_) {
      // Keep default values if loading fails.
    }
  }

  Future<void> _savePreference(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {
      _message('Couldn’t save that. Please try again.');
    }
  }

  Future<void> _syncNotifications() async {
    final service = NotificationService.instance;

    await service.cancelAll();

    if (!notificationsEnabled) return;

    if (morningEnabled) {
      await service.scheduleMorning(
        hour: morningTime ~/ 60,
        minute: morningTime % 60,
      );
    }

    if (checkInEnabled) {
      await service.scheduleCheckIn(
        hour: checkInTime ~/ 60,
        minute: checkInTime % 60,
      );
    }

    if (nightEnabled) {
      await service.scheduleNight(
        hour: nightTime ~/ 60,
        minute: nightTime % 60,
      );
    }
  }

  Future<void> _toggleNotifications(bool value) async {
    if (value) {
      final granted = await NotificationService.instance.requestPermission();

      if (!mounted) return;

      if (!granted) {
        _message('Allow notifications in your phone settings.');
        return;
      }
    }

    setState(() => notificationsEnabled = value);

    await _savePreference('kalma.notifications', value);

    try {
      if (value) {
        await _syncNotifications();
      } else {
        await NotificationService.instance.cancelAll();
      }
    } catch (_) {
      _message('Couldn’t update reminders. Please try again.');
    }
  }

  Future<void> _toggleReminder(
    String key,
    bool value,
    VoidCallback updateState,
  ) async {
    updateState();

    await _savePreference(key, value);

    if (notificationsEnabled) {
      try {
        await _syncNotifications();
      } catch (_) {
        _message('Couldn’t update this reminder.');
      }
    }
  }

  Future<void> _chooseReminderTime(String type) async {
    final currentMinutes = switch (type) {
      'morning' => morningTime,
      'checkin' => checkInTime,
      _ => nightTime,
    };

    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: currentMinutes ~/ 60,
        minute: currentMinutes % 60,
      ),
    );

    if (selected == null || !mounted) return;

    final minutes = selected.hour * 60 + selected.minute;

    setState(() {
      switch (type) {
        case 'morning':
          morningTime = minutes;
          break;
        case 'checkin':
          checkInTime = minutes;
          break;
        case 'night':
          nightTime = minutes;
          break;
      }
    });

    final key = switch (type) {
      'morning' => 'kalma.notifications.morning.time',
      'checkin' => 'kalma.notifications.checkin.time',
      _ => 'kalma.notifications.night.time',
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(key, minutes);

      if (notificationsEnabled) {
        await _syncNotifications();
      }
    } catch (_) {
      _message('Couldn’t save the time.');
    }
  }

  void _message(String message) {
    if (!mounted) return;
    showToast(context, message);
  }

  Future<void> _toggleMemory(bool value) async {
    setState(() => memoryEnabled = value);
    try {
      await MemoryService.instance.setEnabled(value);
      _message(value ? 'Memory is on.' : 'Memory is off and cleared.');
    } catch (_) {
      if (mounted) setState(() => memoryEnabled = !value);
      _message('Couldn’t change this. Please try again.');
    }
  }

  Future<void> _clearMemory() async {
    try {
      await MemoryService.instance.clear();
      _message('Memory cleared.');
    } catch (_) {
      _message('Couldn’t clear memory. Please try again.');
    }
  }

  Future<void> _testMicrophone() async {
    final sound = SoundService();
    final started = await sound.start();

    if (!started) {
      await sound.dispose();
      _message('Can’t open the microphone. Check its permission in settings.');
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

    final result = await _showSheet<Map<String, String>>(
      context,
      _EditProfileSheet(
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

      if (newPhone.isNotEmpty) {
        final oldPhone = await AuthService.instance.getPhoneNumber();
        if (newPhone != oldPhone) {
          await AuthService.instance.updatePhoneNumber(newPhone);
        }
      }

      if (newEmail.toLowerCase() != oldEmail.toLowerCase()) {
        _message('Saved. Check your new email to verify it.');
      } else {
        _message('Profile saved.');
      }

      if (mounted) {
        setState(_loadProfile);
      }
    } on FirebaseAuthException {
      _message('Couldn’t save your profile. Please try again.');
    } catch (_) {
      _message('Something went wrong. Please try again.');
    }
  }

  Future<void> _changePassword() async {
    final result = await _showSheet<Map<String, String>>(
      context,
      const _ChangePasswordSheet(),
    );

    if (result == null || !mounted) return;

    try {
      await AuthService.instance.changePassword(
        currentPassword: result['currentPassword'] ?? '',
        newPassword: result['newPassword'] ?? '',
      );

      _message('Password updated.');
    } on FirebaseAuthException {
      _message('Couldn’t update it. Check your current password.');
    } catch (_) {
      _message('Something went wrong. Please try again.');
    }
  }

  Future<void> _linkGoogleAccount() async {
    if (_hasGoogleProvider) return;

    try {
      await AuthService.instance.linkGoogleAccount();

      if (!mounted) return;

      setState(() {});
      _message('Google account linked.');
    } on FirebaseAuthException {
      _message('Couldn’t link it. It may belong to another account.');
    } catch (_) {
      _message('Linking didn’t work. Please try again.');
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _ConfirmDialog(
        icon: Icons.logout_rounded,
        title: 'Log out?',
        confirmLabel: 'Log out',
        onCancel: () => Navigator.pop(dialogContext, false),
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );

    if (confirm == true) {
      try {
        await AuthService.instance.logout();

        if (!mounted) return;

        AppRouter.instance.go(KPage.welcome);
      } catch (_) {
        _message('Couldn’t log out. Please try again.');
      }
    }
  }

  Future<void> _deleteAccount() async {
    if (!_hasPasswordProvider) {
      _message('Deleting a Google-only account isn’t available yet.');
      return;
    }

    final password = await _showSheet<String>(
      context,
      const _DeleteAccountSheet(),
    );

    if (password == null || !mounted) return;

    try {
      await MemoryService.instance.clear();

      await AuthService.instance.deleteAccount(password);

      if (!mounted) return;

      AppRouter.instance.go(KPage.welcome);
    } on FirebaseAuthException {
      _message('Couldn’t delete the account. Check your password.');
    } catch (_) {
      _message('Deletion failed. Please try again.');
    }
  }

  void _openPrivacyNotice() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Privacy policy'),
        content: const Text('Your privacy is important to us. KALMA uses your information only to provide and improve your wellness experience, and we handle it carefully and respectfully.'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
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

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final errorColor = Theme.of(context).colorScheme.error;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxW),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(_s4, _s4, _s4, _s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(p),
              const SizedBox(height: _s6),

              // ── Reminders ──
              _Group(
                title: 'Reminders',
                children: [
                  _SwitchRow(
                    icon: Icons.notifications_none_rounded,
                    title: 'Daily reminders',
                    value: notificationsEnabled,
                    onChanged: _toggleNotifications,
                  ),
                  if (notificationsEnabled) ...[
                    _ReminderRow(
                      icon: Icons.wb_sunny_outlined,
                      title: 'Morning',
                      enabled: morningEnabled,
                      minutes: morningTime,
                      onChanged: (value) => _toggleReminder(
                        'kalma.notifications.morning',
                        value,
                        () => setState(() => morningEnabled = value),
                      ),
                      onTimeTap: () => _chooseReminderTime('morning'),
                    ),
                    _ReminderRow(
                      icon: Icons.mood_outlined,
                      title: 'Mood check-in',
                      enabled: checkInEnabled,
                      minutes: checkInTime,
                      onChanged: (value) => _toggleReminder(
                        'kalma.notifications.checkin',
                        value,
                        () => setState(() => checkInEnabled = value),
                      ),
                      onTimeTap: () => _chooseReminderTime('checkin'),
                    ),
                    _ReminderRow(
                      icon: Icons.nightlight_outlined,
                      title: 'Night',
                      enabled: nightEnabled,
                      minutes: nightTime,
                      onChanged: (value) => _toggleReminder(
                        'kalma.notifications.night',
                        value,
                        () => setState(() => nightEnabled = value),
                      ),
                      onTimeTap: () => _chooseReminderTime('night'),
                    ),
                  ],
                ],
              ),

              // ── Privacy ──
              const SizedBox(height: _s4),
              _Group(
                title: 'Privacy',
                children: [
                  _SwitchRow(
                    icon: Icons.psychology_outlined,
                    title: 'Remember our chats',
                    subtitle: 'Stored on this device only',
                    value: memoryEnabled,
                    onChanged: _toggleMemory,
                  ),
                  if (memoryEnabled)
                    _NavRow(
                      icon: Icons.delete_sweep_outlined,
                      title: 'Clear memory',
                      onTap: _clearMemory,
                    ),
                ],
              ),

              // ── Appearance ──
              const SizedBox(height: _s4),
              _Group(
                title: 'Appearance',
                children: [
                  _SwitchRow(
                    icon: Icons.dark_mode_outlined,
                    title: 'Dark mode',
                    value: isDark,
                    onChanged: (_) => ThemeController.instance.toggle(context),
                  ),
                ],
              ),

              // ── Account ──
              const SizedBox(height: _s4),
              _Group(
                title: 'Account',
                children: [
                  if (_hasPasswordProvider)
                    _NavRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'Change password',
                      onTap: _changePassword,
                    ),
                  _NavRow(
                    icon: Icons.account_circle_outlined,
                    title: _hasGoogleProvider
                        ? 'Google linked'
                        : 'Link Google account',
                    trailing: _hasGoogleProvider
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: p.pr,
                            size: 22,
                          )
                        : null,
                    onTap: _hasGoogleProvider ? null : _linkGoogleAccount,
                  ),
                ],
              ),

              // ── Support ──
              const SizedBox(height: _s4),
              _Group(
                title: 'Support',
                children: [
                  _NavRow(
                    icon: Icons.help_outline_rounded,
                    title: 'Help & support',
                    onTap: _openSupport,
                  ),
                  _NavRow(
                    icon: Icons.mic_none_rounded,
                    title: 'Test microphone',
                    onTap: _testMicrophone,
                  ),
                  _NavRow(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy policy',
                    onTap: _openPrivacyNotice,
                  ),
                ],
              ),

              // ── Exit ──
              const SizedBox(height: _s6),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(_minTap + 4),
                  foregroundColor: p.ink,
                  side: BorderSide(color: p.ln, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded, size: 20),
                label: const Text(
                  'Log out',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: _s2),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(_minTap),
                  foregroundColor: errorColor,
                ),
                onPressed: _deleteAccount,
                child: const Text('Delete account'),
              ),
              const SizedBox(height: _s2),
              Center(
                child: Text(
                  'Kalma • Your space to breathe',
                  style: TextStyle(fontSize: 13, color: p.mu),
                ),
              ),
              const SizedBox(height: _s4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(KPalette p) {
    final email = _user?.email ?? '';

    return Container(
      padding: const EdgeInsets.all(_s4),
      decoration: BoxDecoration(
        color: p.sf,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.ln),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: FutureBuilder<String>(
              future: _usernameFuture,
              builder: (context, snapshot) {
                final username = (snapshot.data ?? '').trim();
                final display = username.isNotEmpty
                    ? username
                    : (email.isNotEmpty ? email.split('@').first : '');

                return Column(
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 72,
                        height: 72,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.soft,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.pr.withValues(alpha: 0.35),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          _initials(display),
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: p.pr,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: _s3),
                    Semantics(
                      header: true,
                      child: Text(
                        display.isEmpty ? 'Your profile' : display,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: _s1),
            Text(
              email,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: p.mu),
            ),
          ],
          FutureBuilder<String>(
            future: _phoneNumberFuture,
            builder: (context, snapshot) {
              final phone = (snapshot.data ?? '').trim();

              if (phone.isEmpty) return const SizedBox.shrink();

              return Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  phone,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: p.mu),
                ),
              );
            },
          ),
          const SizedBox(height: _s4),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(_minTap),
              foregroundColor: p.pr,
              side: BorderSide(color: p.pr.withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: _editProfile,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text(
              'Edit profile',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Building blocks
// ─────────────────────────────────────────────────────────────────────────────

/// Titled card that holds a list of rows separated by hairlines.
class _Group extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Group({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final rows = children;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: _s1, bottom: _s2),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.mu,
              ),
            ),
          ),
        ),
        Material(
          color: p.sf,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: p.ln),
          ),
          child: AnimatedSize(
            duration: _dur(context),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 56,
                      color: p.ln,
                    ),
                  rows[i],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Switch row: whole row toggles, labelled for screen readers by SwitchListTile.
class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: _s4),
      minTileHeight: 60,
      secondary: Icon(icon, color: p.pr, size: 24),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: p.ink,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(fontSize: 13, color: p.mu)),
      value: value,
      onChanged: (v) {
        HapticFeedback.selectionClick();
        onChanged(v);
      },
    );
  }
}

/// Tappable row with an optional trailing widget (chevron by default).
class _NavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _NavRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: _s4),
      minTileHeight: 60,
      leading: Icon(icon, color: p.pr, size: 24),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: p.ink,
        ),
      ),
      trailing: trailing ??
          (onTap == null
              ? null
              : Icon(Icons.chevron_right_rounded, color: p.mu, size: 24)),
      onTap: onTap,
    );
  }
}

/// One reminder: icon, name, tappable time chip, on/off switch.
class _ReminderRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool enabled;
  final int minutes;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTimeTap;

  const _ReminderRow({
    required this.icon,
    required this.title,
    required this.enabled,
    required this.minutes,
    required this.onChanged,
    required this.onTimeTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final time =
        TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_s4, _s1, _s4, _s1),
        child: Row(
          children: [
            Icon(icon, color: enabled ? p.pr : p.mu, size: 24),
            const SizedBox(width: _s4),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: enabled ? p.ink : p.mu,
                ),
              ),
            ),
            Semantics(
              button: true,
              label: '$title time, $time. Tap to change.',
              excludeSemantics: true,
              onTap: enabled ? onTimeTap : null,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: enabled ? onTimeTap : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _minTap),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _s1),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: _s3,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: enabled ? p.soft : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          time,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: enabled ? p.pr : p.mu,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Semantics(
              label: title,
              child: Switch(value: enabled, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dialogs & sheets
// ─────────────────────────────────────────────────────────────────────────────

class _ConfirmDialog extends StatelessWidget {
  final IconData icon;
  final String title;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  const _ConfirmDialog({
    required this.icon,
    required this.title,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      icon: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(color: p.soft, shape: BoxShape.circle),
        child: Icon(icon, size: 28, color: p.pr),
      ),
      title: Text(title, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actionsOverflowAlignment: OverflowBarAlignment.center,
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(110, 48)),
          onPressed: onCancel,
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 48)),
          onPressed: onConfirm,
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

class _SheetBody extends StatelessWidget {
  final String title;
  final Widget child;

  const _SheetBody({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(_s4, 0, _s4, _s4),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxW),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
                const SizedBox(height: _s4),
                child,
              ],
            ),
          ),
        ),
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
    final p = KPalette.of(context);
    final heard = _peak >= 0.12;

    final IconData icon;
    final String message;

    if (!_done) {
      icon = Icons.mic_rounded;
      message = 'Say a few words…';
    } else if (heard) {
      icon = Icons.check_circle_rounded;
      message = 'Your microphone works.';
    } else {
      icon = Icons.mic_off_rounded;
      message = 'No sound heard. It may be blocked, muted, or in use by '
          'another app.';
    }

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('Microphone test', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Icon(
              icon,
              size: 40,
              color:
                  _done && !heard ? Theme.of(context).colorScheme.error : p.pr,
            ),
          ),
          const SizedBox(height: _s3),
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.4, color: p.ink),
            ),
          ),
          const SizedBox(height: _s4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _level.clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              color: p.pr,
              backgroundColor: p.ln,
            ),
          ),
          if (!_done) ...[
            const SizedBox(height: _s2),
            Text(
              '${((_totalTenths - _tick) / 10).ceil()} s',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: p.mu),
            ),
          ],
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(110, 48)),
          onPressed: () => Navigator.pop(context),
          child: Text(_done ? 'Close' : 'Cancel'),
        ),
      ],
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.initialUsername,
    required this.initialEmail,
    required this.initialPhoneNumber,
  });

  final String initialUsername;
  final String initialEmail;
  final String initialPhoneNumber;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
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
    final p = KPalette.of(context);

    return _SheetBody(
      title: 'Edit profile',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _usernameController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(fontSize: 16, color: p.ink),
              decoration: kInput(context, 'Username'),
              validator: (value) {
                if (value == null || value.trim().length < 3) {
                  return 'Use at least 3 characters.';
                }
                return null;
              },
            ),
            const SizedBox(height: _s3),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              style: TextStyle(fontSize: 16, color: p.ink),
              decoration: kInput(context, 'Email').copyWith(
                helperText: 'A new email needs verifying.',
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                  return 'Enter a valid email.';
                }
                return null;
              },
            ),
            const SizedBox(height: _s3),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              style: TextStyle(fontSize: 16, color: p.ink),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              maxLength: 11,
              decoration: kInput(context, 'Phone number (optional)').copyWith(
                hintText: '09XXXXXXXXX',
                counterText: '',
              ),
              onFieldSubmitted: (_) => _save(),
              validator: (value) {
                final phone = value?.trim() ?? '';
                if (phone.isEmpty) return null;
                if (!RegExp(r'^09\d{9}$').hasMatch(phone)) {
                  return 'Use 11 digits starting with 09.';
                }
                return null;
              },
            ),
            const SizedBox(height: _s4),
            BtnRow(
              KButton('Cancel', () => Navigator.of(context).pop(), ghost: true),
              KButton('Save', _save),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _show = false;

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

  InputDecoration _decoration(String label, {bool withToggle = false}) {
    final base = kInput(context, label);
    if (!withToggle) return base;

    return base.copyWith(
      suffixIcon: IconButton(
        tooltip: _show ? 'Hide passwords' : 'Show passwords',
        icon: Icon(
          _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
        onPressed: () => setState(() => _show = !_show),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return _SheetBody(
      title: 'Change password',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _currentController,
              obscureText: !_show,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.password],
              style: TextStyle(fontSize: 16, color: p.ink),
              decoration: _decoration('Current password', withToggle: true),
              validator: (value) => value == null || value.isEmpty
                  ? 'Enter your current password.'
                  : null,
            ),
            const SizedBox(height: _s3),
            TextFormField(
              controller: _newController,
              obscureText: !_show,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              style: TextStyle(fontSize: 16, color: p.ink),
              decoration: _decoration('New password').copyWith(
                helperText: 'At least 8 characters',
              ),
              validator: (value) => value == null || value.length < 8
                  ? 'Use at least 8 characters.'
                  : null,
            ),
            const SizedBox(height: _s3),
            TextFormField(
              controller: _confirmController,
              obscureText: !_show,
              textInputAction: TextInputAction.done,
              style: TextStyle(fontSize: 16, color: p.ink),
              decoration: _decoration('Confirm new password'),
              onFieldSubmitted: (_) => _submit(),
              validator: (value) => value != _newController.text
                  ? 'Passwords don’t match.'
                  : null,
            ),
            const SizedBox(height: _s4),
            BtnRow(
              KButton('Cancel', () => Navigator.of(context).pop(), ghost: true),
              KButton('Update', _submit),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final _passwordController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (_passwordController.text.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    Navigator.of(context).pop(_passwordController.text);
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final cs = Theme.of(context).colorScheme;

    return _SheetBody(
      title: 'Delete your account?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(Icons.warning_amber_rounded, color: cs.error),
              ),
              const SizedBox(width: _s2),
              Expanded(
                child: Text(
                  'This permanently removes your account and saved profile. '
                  'It can’t be undone.',
                  style: TextStyle(fontSize: 14, height: 1.4, color: p.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: _s4),
          TextField(
            controller: _passwordController,
            obscureText: true,
            textInputAction: TextInputAction.done,
            style: TextStyle(fontSize: 16, color: p.ink),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _confirm(),
            decoration: kInput(context, 'Password to confirm').copyWith(
              errorText: _error,
            ),
          ),
          const SizedBox(height: _s4),
          BtnRow(
            KButton('Cancel', () => Navigator.of(context).pop(), ghost: true),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
                minimumSize: const Size.fromHeight(_minTap + 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _confirm,
              child: const Text(
                'Delete',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
