import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../services/ai_service.dart';
import '../services/orb_message_service.dart';
import '../services/pattern_service.dart';
import '../services/wellness_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/wellness_recommendation_card.dart';

const Map<String, String> _moodEmoji = {
  'happy': '😊',
  'calm': '😌',
  'grateful': '🥰',
  'okay': '🙂',
  'anxious': '😟',
  'sad': '😢',
  'angry': '😠',
  'overwhelmed': '😣',
  'tired': '😴',
};

const double _kRadius = 24;
const double _kSurfaceAlpha = 0.92;

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _greeting(DateTime now) {
  if (now.hour < 12) return 'Good morning';
  if (now.hour < 18) return 'Good afternoon';
  return 'Good evening';
}

/// One semantic node per tappable element: label + role + tap action.
Widget _a11yButton(Widget child, {String? label}) {
  return MergeSemantics(
    child: Semantics(button: true, label: label, child: child),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _moodLoaded = false;
  String? _mood;
  int _intensity = 3;
  bool _checkedInToday = false;

  bool _suggestionsOpen = false;

  String? _aiLine;

  @override
  void initState() {
    super.initState();
    _loadLatestMood();
  }

  Future<void> _loadLatestMood() async {
    try {
      final doc = await WellnessService.instance.latestMood();

      if (!mounted) return;

      if (doc == null) {
        setState(() => _moodLoaded = true);
        _loadAiLine();
        return;
      }

      final data = doc.data();
      final created = data['createdAt'];
      final now = DateTime.now();

      var today = false;

      if (created is Timestamp) {
        final d = created.toDate().toLocal();
        today = d.year == now.year && d.month == now.month && d.day == now.day;
      } else if (created == null) {
        today = true;
      }

      setState(() {
        _mood = data['mood'] as String? ?? 'Okay';
        _intensity = (data['intensity'] as num?)?.toInt() ?? 3;
        _checkedInToday = today;
        _moodLoaded = true;
      });

      _loadAiLine();
    } catch (_) {
      if (!mounted) return;
      setState(() => _moodLoaded = true);
    }
  }

  Future<void> _loadAiLine() async {
    final patternContext = await PatternService.instance.contextForAi();
    final line = await AiService.instance.orbLine(
      now: DateTime.now(),
      latestMood: _mood,
      intensity: _mood == null ? null : _intensity,
      checkedInToday: _checkedInToday,
      patternContext: patternContext,
    );

    if (!mounted || line == null) return;

    setState(() => _aiLine = line);
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    final message = _aiLine ??
        OrbMessageService.forHome(
          now: DateTime.now(),
          latestMood: _mood,
          checkedInToday: _checkedInToday,
        );

    // The orb is drawn by the app shell above this page and is untouched.
    // Profile & Settings now lives in the shell's bottom navigation bar.
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Reveal(index: 0, child: _buildHero(p, message)),
            const SizedBox(height: 12),
            _Reveal(index: 1, child: _buildSupportPill(p)),
            const SizedBox(height: 32),
            _Reveal(index: 2, child: _buildBento(p)),
            const SizedBox(height: 16),
            _Reveal(index: 3, child: _buildCheckinCard(p)),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Hero (speaks from the orb) ─────────────────────────

  Widget _buildHero(KPalette p, String message) {
    final router = AppRouter.instance;

    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.pr,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: p.pr.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -48,
            right: -36,
            child: _Glow(size: 160, color: p.pi.withValues(alpha: 0.10)),
          ),
          Positioned(
            bottom: -56,
            left: -44,
            child: _Glow(size: 140, color: p.pi.withValues(alpha: 0.07)),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<OrbMode>(
                  valueListenable: OrbController.instance.modeN,
                  builder: (context, mode, _) {
                    final info = modeInfo[mode]!;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: p.pi,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _greeting(DateTime.now()),
                                style: TextStyle(
                                  color: p.pi,
                                  fontSize: 13,
                                  letterSpacing: 0.6,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${info.name} · ${info.desc}',
                          style: TextStyle(
                            color: p.pi.withValues(alpha: 0.85),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: Text(
                    message,
                    key: ValueKey(message),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.pi,
                      fontSize: 21,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _HeroButton(
                        icon: Icons.mic_rounded,
                        label: 'Talk to Kalma',
                        primary: true,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          router.startChatInVoiceMode = true;
                          router.go(KPage.chat);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: _HeroButton(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'Chat',
                        onTap: () {
                          router.startChatInVoiceMode = false;
                          router.go(KPage.chat);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // The small tail points up at the orb so the message reads as its voice.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(padding: const EdgeInsets.only(top: 11), child: card),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(
            child: ExcludeSemantics(
              child: CustomPaint(
                size: const Size(26, 12),
                painter: _TailPainter(color: p.pr),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────── Slim, always-visible support ─────────────────────

  Widget _buildSupportPill(KPalette p) {
    return _a11yButton(
      Material(
        color: Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(color: p.pr.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => AppRouter.instance.go(KPage.safety),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.support_agent_rounded, color: p.pr, size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'I need a person now',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ───────────────────────────── Bento actions ─────────────────────────────

  Widget _buildBento(KPalette p) {
    final router = AppRouter.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'What would help right now?',
            style: TextStyle(
              color: p.ink,
              fontSize: 18,
              height: 1.25,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _BentoTile(
                  feature: true,
                  icon: Icons.air_rounded,
                  title: 'Help me calm down',
                  subtitle: 'Take a quiet moment',
                  onTap: () => router.go(KPage.sandali),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _BentoTile(
                      icon: Icons.edit_note_rounded,
                      title: 'Organize my thoughts',
                      subtitle: "Sort what's on your mind",
                      onTap: () => router.go(KPage.linawin),
                    ),
                    const SizedBox(height: 12),
                    _BentoTile(
                      icon: Icons.menu_book_rounded,
                      title: 'Thought Journal',
                      subtitle: 'Write and revisit',
                      onTap: () => router.go(KPage.thoughtJournal),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────────── Mood check-in ─────────────────────────────

  Widget _buildCheckinCard(KPalette p) {
    if (!_moodLoaded) return _CheckinSkeleton(p: p);

    final String? mood = _mood;
    final isToday = mood != null && _checkedInToday;
    final moodName = mood == null ? '' : _cap(mood);
    final emoji = mood == null ? '' : (_moodEmoji[mood.toLowerCase()] ?? '🙂');

    final title = isToday
        ? "You're feeling ${moodName.toLowerCase()}"
        : 'How are you feeling today?';

    final subtitle = mood == null
        ? 'A quick check-in helps Kalma support you better.'
        : 'Last time you felt ${moodName.toLowerCase()}.';

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_kRadius),
      side: BorderSide(
        color: isToday ? p.ln : p.pr.withValues(alpha: 0.35),
      ),
    );

    return Material(
      color: isToday ? p.sf.withValues(alpha: _kSurfaceAlpha) : p.soft,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _a11yButton(
            InkWell(
              onTap: () => AppRouter.instance.go(KPage.moodCheckin),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isToday ? p.soft : p.sf,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: isToday
                          ? ExcludeSemantics(
                              child: Text(
                                emoji,
                                style: const TextStyle(fontSize: 30),
                              ),
                            )
                          : Icon(Icons.mood_rounded, color: p.pr, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 16,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (isToday)
                            Semantics(
                              label: 'Intensity $_intensity out of 5',
                              child: ExcludeSemantics(
                                child: Row(
                                  children: [
                                    _IntensityDots(
                                      value: _intensity,
                                      active: p.pr,
                                      inactive: p.ln,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$_intensity of 5',
                                      style: TextStyle(
                                        color: p.mu,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            Text(
                              subtitle,
                              style: TextStyle(
                                color: p.mu,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isToday ? p.soft : p.pr,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isToday ? 'Update' : 'Check in',
                        style: TextStyle(
                          color: isToday ? p.pr : p.pi,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Divider(height: 1, color: p.ln),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mood != null) ...[
                  Expanded(
                    child: _HalfAction(
                      icon: Icons.auto_awesome_rounded,
                      label: 'Ideas for you',
                      expanded: _suggestionsOpen,
                      onTap: () {
                        setState(() => _suggestionsOpen = !_suggestionsOpen);
                      },
                    ),
                  ),
                  VerticalDivider(width: 1, color: p.ln),
                ],
                Expanded(
                  child: _HalfAction(
                    icon: Icons.insights_rounded,
                    label: 'Mood history',
                    onTap: () => AppRouter.instance.go(KPage.moodHistory),
                  ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: (mood != null && _suggestionsOpen)
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: WellnessSuggestions(
                      mood: mood,
                      intensity: _intensity,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════ Reusable pieces ═══════════════════════════

/// Fades + lifts a block in on first build, later blocks slightly slower.
/// Skipped when the user has reduced-motion enabled.
class _Reveal extends StatelessWidget {
  final int index;
  final Widget child;

  const _Reveal({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + index * 90),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 14),
            child: child,
          ),
        );
      },
    );
  }
}

class _Glow extends StatelessWidget {
  final double size;
  final Color color;

  const _Glow({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  final Color color;

  const _TailPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.color != color;
}

/// Button inside the hero card. Primary = inverted fill, otherwise outlined.
class _HeroButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  const _HeroButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final fg = primary ? p.pr : p.pi;
    const radius = BorderRadius.all(Radius.circular(26));

    return _a11yButton(
      Material(
        color: primary ? p.pi : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: primary
              ? BorderSide.none
              : BorderSide(color: p.pi.withValues(alpha: 0.55)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: fg, size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 15,
                        fontWeight: primary ? FontWeight.w800 : FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bento tile. `feature` makes a tall, tinted tile that stretches to the
/// height of its row; normal tiles size to their content.
class _BentoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool feature;
  final VoidCallback onTap;

  const _BentoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.feature = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_kRadius),
      side: BorderSide(
        color: feature ? p.pr.withValues(alpha: 0.30) : p.ln,
      ),
    );

    final iconBox = feature ? 52.0 : 40.0;

    return _a11yButton(
      Material(
        color: feature ? p.soft : p.sf.withValues(alpha: _kSurfaceAlpha),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: feature ? 200 : 116),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: iconBox,
                    height: iconBox,
                    decoration: BoxDecoration(
                      color: feature ? p.sf : p.soft,
                      borderRadius: BorderRadius.circular(feature ? 18 : 13),
                    ),
                    child: Icon(icon, color: p.pr, size: feature ? 28 : 22),
                  ),
                  if (feature) const Spacer() else const SizedBox(height: 16),
                  Text(
                    title,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: feature ? 18 : 14,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(color: p.mu, fontSize: 12, height: 1.35),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Half-width action in the check-in card footer.
class _HalfAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool? expanded;
  final VoidCallback onTap;

  const _HalfAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.expanded,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return MergeSemantics(
      child: Semantics(
        button: true,
        expanded: expanded,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: p.pr, size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (expanded != null) ...[
                    const SizedBox(width: 2),
                    AnimatedRotation(
                      turns: expanded! ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: p.mu,
                        size: 22,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IntensityDots extends StatelessWidget {
  final int value;
  final Color active;
  final Color inactive;

  const _IntensityDots({
    required this.value,
    required this.active,
    required this.inactive,
  });

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 5);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        return Container(
          margin: EdgeInsets.only(right: i == 4 ? 0 : 4),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < v ? active : inactive,
          ),
        );
      }),
    );
  }
}

/// Placeholder while the latest mood loads, sized like the real card.
class _CheckinSkeleton extends StatelessWidget {
  final KPalette p;

  const _CheckinSkeleton({required this.p});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: p.ln.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(6),
          ),
        );

    return Semantics(
      label: 'Loading your check-in',
      child: ExcludeSemantics(
        child: Container(
          constraints: const BoxConstraints(minHeight: 132),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.sf.withValues(alpha: _kSurfaceAlpha),
            borderRadius: BorderRadius.circular(_kRadius),
            border: Border.all(color: p.ln),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: p.ln.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    bar(170, 14),
                    const SizedBox(height: 10),
                    bar(120, 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
