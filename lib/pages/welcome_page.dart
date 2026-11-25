import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../state/app_state.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage>
    with TickerProviderStateMixin {
  late final AnimationController _mascotController;
  late final AnimationController _buttonController;
  late final AnimationController _decorationController;
  late final AnimationController _rollController;

  late final Animation<double> _mascotBounce;
  late final Animation<double> _buttonBeat;
  late final Animation<double> _decorationFloat;
  late final Animation<double> _rollRotation;
  late final Animation<double> _rollScale;

  bool _isRolling = false;

  @override
  void initState() {
    super.initState();

    _mascotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _mascotBounce = Tween<double>(
      begin: 0,
      end: -14,
    ).animate(
      CurvedAnimation(
        parent: _mascotController,
        curve: Curves.easeInOut,
      ),
    );

    _mascotController.repeat(reverse: true);

    _buttonController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _buttonBeat = Tween<double>(
      begin: 1.0,
      end: 1.045,
    ).animate(
      CurvedAnimation(
        parent: _buttonController,
        curve: Curves.easeInOut,
      ),
    );

    _buttonController.repeat(reverse: true);

    _decorationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _decorationFloat = Tween<double>(
      begin: -5,
      end: 5,
    ).animate(
      CurvedAnimation(
        parent: _decorationController,
        curve: Curves.easeInOut,
      ),
    );

    _decorationController.repeat(reverse: true);

    _rollController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _rollRotation = Tween<double>(
      begin: 0,
      end: 2 * math.pi,
    ).animate(
      CurvedAnimation(
        parent: _rollController,
        curve: Curves.easeInOut,
      ),
    );

    _rollScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 0.82,
        ).chain(
          CurveTween(curve: Curves.easeOut),
        ),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.82,
          end: 1.08,
        ).chain(
          CurveTween(curve: Curves.easeInOut),
        ),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.08,
          end: 1.0,
        ).chain(
          CurveTween(curve: Curves.easeIn),
        ),
        weight: 25,
      ),
    ]).animate(_rollController);
  }

  Future<void> _rollMascot() async {
    if (_isRolling) return;

    setState(() {
      _isRolling = true;
    });

    if (MediaQuery.of(context).disableAnimations) {
      setState(() {
        _isRolling = false;
      });
      return;
    }

    try {
      await _rollController.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }

    if (!mounted) return;

    setState(() {
      _isRolling = false;
    });
  }

  @override
  void dispose() {
    _mascotController.dispose();
    _buttonController.dispose();
    _decorationController.dispose();
    _rollController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final backgroundTextColor =
        isDark ? const Color(0xFFF1F5EF) : const Color(0xFF243C38);

    final secondaryTextColor =
        isDark ? const Color(0xFFB5C9C0) : const Color(0xFF71817A);

    final accent = isDark ? const Color(0xFF9DDCC5) : const Color(0xFF668B70);

    final backgroundImage = isDark
        ? 'assets/images/kalma_dark_bg.png'
        : 'assets/images/kalma_light_bg.png';

    final mascotImage = isDark
        ? 'assets/images/kalma_mascot_dark.png'
        : 'assets/images/kalma_mascot_light.png';

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            backgroundImage,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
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
          ColoredBox(
            color: theme.colorScheme.surface.withValues(alpha: 0.16),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 420,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            size: 15,
                            color: accent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'YOUR SPACE TO BREATHE',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.auto_awesome,
                            size: 15,
                            color: accent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 250,
                        width: double.infinity,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 195,
                              height: 195,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent.withValues(alpha: 0.10),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.12),
                                    blurRadius: 55,
                                    spreadRadius: 14,
                                  ),
                                ],
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _decorationController,
                              builder: (context, child) {
                                final offset =
                                    reduceMotion ? 0.0 : _decorationFloat.value;

                                return Stack(
                                  children: [
                                    Positioned(
                                      top: 25 + offset,
                                      left: 38,
                                      child: Icon(
                                        Icons.auto_awesome,
                                        size: 23,
                                        color: accent.withValues(alpha: 0.8),
                                      ),
                                    ),
                                    Positioned(
                                      top: 70 - offset,
                                      right: 34,
                                      child: Icon(
                                        Icons.star_rounded,
                                        size: 21,
                                        color: accent.withValues(alpha: 0.7),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: 35 + offset,
                                      left: 62,
                                      child: Icon(
                                        Icons.eco_rounded,
                                        size: 23,
                                        color: accent.withValues(alpha: 0.75),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: 55 - offset,
                                      right: 54,
                                      child: Icon(
                                        Icons.auto_awesome,
                                        size: 18,
                                        color: accent.withValues(alpha: 0.8),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            GestureDetector(
                              onTap: _rollMascot,
                              behavior: HitTestBehavior.opaque,
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  _mascotController,
                                  _rollController,
                                ]),
                                builder: (context, child) {
                                  final bounce = reduceMotion || _isRolling
                                      ? 0.0
                                      : _mascotBounce.value;

                                  final rotation =
                                      reduceMotion ? 0.0 : _rollRotation.value;

                                  final scale =
                                      reduceMotion ? 1.0 : _rollScale.value;

                                  return Transform.translate(
                                    offset: Offset(0, bounce),
                                    child: Transform.rotate(
                                      angle: rotation,
                                      child: Transform.scale(
                                        scale: scale,
                                        child: child,
                                      ),
                                    ),
                                  );
                                },
                                child: Image.asset(
                                  mascotImage,
                                  height: 220,
                                  width: double.infinity,
                                  fit: BoxFit.contain,
                                  errorBuilder: (
                                    context,
                                    error,
                                    stackTrace,
                                  ) {
                                    debugPrint(
                                      'Mascot image error: $error',
                                    );

                                    return Icon(
                                      Icons.spa_rounded,
                                      size: 90,
                                      color: accent,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'KALMA',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3,
                          color: backgroundTextColor,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'A gentle space to pause, breathe, and begin again.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: secondaryTextColor,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "One moment at a time. You're welcome here.",
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 34),
                      AnimatedBuilder(
                        animation: _buttonController,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: reduceMotion ? 1 : _buttonBeat.value,
                            child: child,
                          );
                        },
                        child: SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: FilledButton(
                            onPressed: () {
                              AppRouter.instance.go(KPage.login);
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: isDark
                                  ? const Color(0xFF102B36)
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              elevation: 3,
                            ),
                            child: const Text(
                              'Get Started',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'A little space just for you',
                        style: TextStyle(
                          fontSize: 12,
                          color: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
