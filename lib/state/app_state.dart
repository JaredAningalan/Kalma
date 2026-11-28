import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';

enum KPage {
  welcome,
  login,
  signup,
  forgotPassword,
  verification,
  home,
  sandali,
  linawin,
  kasama,
  chat,
  silentMode,
  safety,
  profile,
  settings,
  moodCheckin,
  thoughtJournal,
  moodHistory,
}

const Map<KPage, OrbMode> pageMode = {
  KPage.welcome: OrbMode.idle,
  KPage.login: OrbMode.idle,
  KPage.signup: OrbMode.idle,
  KPage.forgotPassword: OrbMode.idle,
  KPage.verification: OrbMode.idle,
  KPage.home: OrbMode.idle,
  KPage.sandali: OrbMode.calm,
  KPage.linawin: OrbMode.clear,
  KPage.kasama: OrbMode.connect,
  KPage.chat: OrbMode.speak,
  KPage.silentMode: OrbMode.silent,
  KPage.safety: OrbMode.crisis,
  KPage.profile: OrbMode.idle,
  KPage.settings: OrbMode.idle,
  KPage.moodCheckin: OrbMode.idle,
  KPage.thoughtJournal: OrbMode.idle,
  KPage.moodHistory: OrbMode.idle,
};

class AppRouter extends ChangeNotifier {
  AppRouter._();

  static final AppRouter instance = AppRouter._();

  KPage current = KPage.welcome;

  String? pendingVoiceText;

  bool startChatInVoiceMode = false;

  void go(KPage page) {
    if (page == current) return;

    current = page;
    OrbController.instance.setMode(pageMode[page]!);
    notifyListeners();
  }
}

class ThemeController extends ChangeNotifier {
  ThemeController._();

  static final ThemeController instance = ThemeController._();

  ThemeMode mode = ThemeMode.system;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString('kalma.theme');

      if (value == 'light') mode = ThemeMode.light;
      if (value == 'dark') mode = ThemeMode.dark;
    } catch (_) {}
  }

  Future<void> toggle(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    mode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'kalma.theme',
        isDark ? 'light' : 'dark',
      );
    } catch (_) {}
  }
}
