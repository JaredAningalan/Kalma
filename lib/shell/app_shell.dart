import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../pages/chat_page.dart';
import '../pages/forgot_password_page.dart';
import '../pages/home_page.dart';
import '../pages/sandali_page.dart';
import '../pages/kasama_page.dart';
import '../pages/linawin_page.dart';
import '../pages/login_page.dart';
import '../pages/mood_checkin_page.dart';
import '../pages/mood_history_page.dart';
import '../pages/thought_journal_page.dart';
import '../pages/profile_page.dart';
import '../pages/safety_page.dart';
import '../pages/signup_page.dart';
import '../pages/silent_mode_page.dart';
import '../pages/verification_page.dart';
import '../pages/welcome_page.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/orb_stage.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scroll = ScrollController();

  StreamSubscription<User?>? _authSubscription;

  User? _authUser;
  bool _authReady = false;

  @override
  void initState() {
    super.initState();

    AppRouter.instance.addListener(_toTop);

    _authSubscription = FirebaseAuth.instance.userChanges().listen(
      _handleAuthChange,
      onError: (_) {
        if (mounted) {
          setState(() {
            _authUser = FirebaseAuth.instance.currentUser;
            _authReady = true;
          });
        }
      },
    );
  }

  void _handleAuthChange(User? user) {
    if (!mounted) return;

    setState(() {
      _authUser = user;
      _authReady = true;
    });

    final current = AppRouter.instance.current;

    if (user == null) {
      if (!_isPublicPage(current)) {
        AppRouter.instance.go(KPage.welcome);
      }
      return;
    }

    if (!user.emailVerified) {
      if (current != KPage.verification) {
        AppRouter.instance.go(KPage.verification);
      }
      return;
    }

    if (current == KPage.verification) return;

    if (_isStandalonePage(current)) {
      AppRouter.instance.go(KPage.home);
    }
  }

  bool _isPublicPage(KPage page) {
    return page == KPage.welcome ||
        page == KPage.login ||
        page == KPage.signup ||
        page == KPage.forgotPassword ||
        page == KPage.verification;
  }

  bool _isStandalonePage(KPage page) {
    return page == KPage.welcome ||
        page == KPage.login ||
        page == KPage.signup ||
        page == KPage.forgotPassword ||
        page == KPage.verification;
  }

  void _toTop() {
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    AppRouter.instance.removeListener(_toTop);
    _authSubscription?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Widget _pageFor(KPage page) {
    switch (page) {
      case KPage.welcome:
        return const WelcomePage();

      case KPage.login:
        return const LoginPage();

      case KPage.signup:
        return const SignupPage();

      case KPage.forgotPassword:
        return const ForgotPasswordPage();

      case KPage.verification:
        return const VerificationPage();

      case KPage.home:
        return const HomePage();

      case KPage.sandali:
        return const SandaliPage();

      case KPage.linawin:
        return const LinawinPage();

      case KPage.kasama:
        return const KasamaPage();

      case KPage.chat:
        return const ChatPage();

      case KPage.silentMode:
        return const SilentModePage();

      case KPage.safety:
        return const SafetyPage();

      case KPage.moodCheckin:
        return const MoodCheckinPage();

      case KPage.thoughtJournal:
        return const ThoughtJournalPage();

      case KPage.moodHistory:
        return const MoodHistoryPage();

      case KPage.profile:
      case KPage.settings:
        return const ProfilePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_authReady) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: AppRouter.instance,
      builder: (context, _) {
        final requestedPage = AppRouter.instance.current;

        late final KPage page;

        if (_authUser == null) {
          page = _isPublicPage(requestedPage) ? requestedPage : KPage.welcome;
        } else if (!_authUser!.emailVerified) {
          page = KPage.verification;
        } else if (requestedPage == KPage.verification) {
          page = KPage.verification;
        } else {
          page = _isStandalonePage(requestedPage) ? KPage.home : requestedPage;
        }

        if (_isStandalonePage(page)) {
          return _pageFor(page);
        }

        final p = KPalette.of(context);
        final isDark = Theme.of(context).brightness == Brightness.dark;

        final showOrb = page != KPage.profile && page != KPage.settings;

        final isProfile = page == KPage.profile || page == KPage.settings;

        return PopScope(
          canPop: page == KPage.home,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              AppRouter.instance.go(KPage.home);
            }
          },
          child: Scaffold(
            backgroundColor: p.bg,
            body: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  isDark
                      ? 'assets/images/kalma_dark_bg.png'
                      : 'assets/images/kalma_light_bg.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    debugPrint('Kalma background image error: $error');

                    return DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? const [
                                  Color(0xFF102B36),
                                  Color(0xFF173E49),
                                  Color(0xFF10252F),
                                ]
                              : const [
                                  Color(0xFFFFF9EC),
                                  Color(0xFFF0F5E9),
                                  Color(0xFFE5F2E9),
                                ],
                        ),
                      ),
                    );
                  },
                ),
                IgnorePointer(
                  child: ColoredBox(
                    color: isDark
                        ? const Color(0xFF0A1A21).withValues(alpha: 0.30)
                        : const Color(0xFFFFFDF6).withValues(alpha: 0.22),
                  ),
                ),
                SafeArea(
                  child: Column(
                    children: [
                      const _Header(),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _scroll,
                          padding: EdgeInsets.only(
                            bottom: isProfile ? 12 : 20,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 460,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (showOrb) ...[
                                    const SizedBox(height: 8),
                                    const OrbStage(size: 240),
                                    const SizedBox(height: 4),
                                    if (page != KPage.home) ...[
                                      const _OrbLabel(),
                                      const SizedBox(height: 12),
                                    ],
                                  ],
                                  AnimatedSwitcher(
                                    duration: const Duration(
                                      milliseconds: 350,
                                    ),
                                    layoutBuilder: (current, previous) {
                                      return Stack(
                                        alignment: Alignment.topCenter,
                                        children: [
                                          ...previous,
                                          if (current != null) current,
                                        ],
                                      );
                                    },
                                    transitionBuilder: (
                                      child,
                                      animation,
                                    ) {
                                      return FadeTransition(
                                        opacity: animation,
                                        child: SlideTransition(
                                          position: Tween<Offset>(
                                            begin: const Offset(0, 0.025),
                                            end: Offset.zero,
                                          ).animate(animation),
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: KeyedSubtree(
                                      key: ValueKey(page),
                                      child: Padding(
                                        padding: isProfile
                                            ? EdgeInsets.zero
                                            : EdgeInsets.fromLTRB(
                                                20,
                                                page == KPage.home ? 0 : 18,
                                                20,
                                                28,
                                              ),
                                        child: _pageFor(page),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      _Tabs(current: page),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Top header, matching the HTML design: spa icon + greeting on the left,
/// Support pill and profile button on the right.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName?.trim();

    final greetingName =
        displayName != null && displayName.isNotEmpty ? displayName : 'Cadis';

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: Container(
          decoration: BoxDecoration(
            color: p.sf.withValues(alpha: 0.65),
            border: Border(
              bottom: BorderSide(
                color: p.ln.withValues(alpha: 0.6),
              ),
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  height: 60,
                  child: Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Kalma home',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => AppRouter.instance.go(KPage.home),
                          child: Image.asset(
                            'assets/images/kalma_logo.png',
                            width: 36,
                            height: 36,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.favorite_rounded,
                              size: 32,
                              color: p.pr,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Hello, $greetingName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 18,
                            height: 24 / 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.25,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Semantics(
                        button: true,
                        label: 'Safety support',
                        child: Material(
                          color: p.soft,
                          shape: const StadiumBorder(),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: () => AppRouter.instance.go(KPage.safety),
                            child: SizedBox(
                              height: 36,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.support_agent_rounded,
                                      size: 16,
                                      color: p.pr,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Support',
                                      style: TextStyle(
                                        color: p.pr,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrbLabel extends StatelessWidget {
  const _OrbLabel();

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return ValueListenableBuilder<OrbMode>(
      valueListenable: OrbController.instance.modeN,
      builder: (context, mode, _) {
        final info = modeInfo[mode]!;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Text(
                info.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                info.desc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: p.mu,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Tabs extends StatelessWidget {
  final KPage current;

  const _Tabs({required this.current});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    const tabs = [
      (KPage.home, 'Home', Icons.home_rounded),
      (KPage.sandali, 'Sandali', Icons.pause_circle_outline_rounded),
      (KPage.linawin, 'Linawin', Icons.edit_note_rounded),
      (KPage.kasama, 'Kasama', Icons.favorite_border_rounded),
      (KPage.profile, 'Settings', Icons.settings_outlined),
    ];

    // Profile and settings are the same screen, so both light up this tab.
    bool isActive(KPage page) => page == KPage.profile
        ? current == KPage.profile || current == KPage.settings
        : current == page;

    return Container(
      decoration: BoxDecoration(
        color: p.sf.withValues(alpha: 0.78),
        border: Border(
          top: BorderSide(
            color: p.ln.withValues(alpha: 0.65),
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
            child: Row(
              children: [
                for (final tab in tabs)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Semantics(
                        button: true,
                        selected: isActive(tab.$1),
                        label: tab.$2,
                        excludeSemantics: true,
                        onTap: () => AppRouter.instance.go(tab.$1),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () => AppRouter.instance.go(tab.$1),
                          child: AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 220),
                            curve: Curves.easeInOut,
                            height: 58,
                            decoration: BoxDecoration(
                              color: isActive(tab.$1)
                                  ? p.soft.withValues(alpha: 0.95)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(15),
                              border: isActive(tab.$1)
                                  ? Border.all(
                                      color: p.pr.withValues(alpha: 0.12),
                                    )
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  tab.$3,
                                  size: 22,
                                  color: isActive(tab.$1) ? p.pr : p.mu,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tab.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isActive(tab.$1)
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isActive(tab.$1) ? p.pr : p.mu,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
