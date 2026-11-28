import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../services/ai_service.dart';
import '../services/orb_message_service.dart';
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
    final line = await AiService.instance.orbLine(
      now: DateTime.now(),
      latestMood: _mood,
      intensity: _mood == null ? null : _intensity,
      checkedInToday: _checkedInToday,
    );

    if (!mounted || line == null) return;

    setState(() => _aiLine = line);
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final router = AppRouter.instance;

    final message = _aiLine ??
        OrbMessageService.forHome(
          now: DateTime.now(),
          latestMood: _mood,
          checkedInToday: _checkedInToday,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<OrbMode>(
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
        ),
        const SizedBox(height: 13),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Stack(
                key: ValueKey(message),
                alignment: Alignment.topCenter,
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 0,
                    child: CustomPaint(
                      size: const Size(22, 12),
                      painter: _SpeechBubbleTailPainter(
                        fillColor: p.sf.withValues(alpha: 0.95),
                        borderColor: p.ln,
                      ),
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 15,
                    ),
                    decoration: BoxDecoration(
                      color: p.sf.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: p.ln),
                    ),
                    child: Text(
                      message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Center(
          child: TextButton.icon(
            onPressed: () {
              router.startChatInVoiceMode = true;
              router.go(KPage.chat);
            },
            icon: Icon(Icons.mic_rounded, color: p.pr, size: 19),
            label: Text(
              'Tap to talk with Kalma',
              style: TextStyle(
                color: p.pr,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        _SectionHeading(
          p: p,
          title: 'What would you like help with?',
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _ShortcutTile(
              icon: Icons.air_rounded,
              label: 'Help me calm down',
              filled: true,
              onTap: () => router.go(KPage.sandali),
            ),
            const SizedBox(width: 9),
            _ShortcutTile(
              icon: Icons.edit_note_rounded,
              label: 'Organize my thoughts',
              onTap: () => router.go(KPage.linawin),
            ),
            const SizedBox(width: 9),
            _ShortcutTile(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Talk about it',
              onTap: () => router.go(KPage.chat),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _SectionHeading(
          p: p,
          title: 'Your Wellness Tools',
          subtitle: 'Small steps to support your emotional well-being.',
        ),
        const SizedBox(height: 12),
        _buildMoodCheckinTile(p),
        _wellnessShortcut(
          p: p,
          icon: Icons.edit_note_rounded,
          title: 'Thought Journal',
          subtitle: 'Write and revisit your reflections.',
          onTap: () => router.go(KPage.thoughtJournal),
        ),
        _wellnessShortcut(
          p: p,
          icon: Icons.insights_rounded,
          title: 'Mood History',
          subtitle: 'Review your emotional patterns.',
          onTap: () => router.go(KPage.moodHistory),
        ),
        const SizedBox(height: 8),
        _buildProfileCard(p),
        const SizedBox(height: 10),
        _buildSafetyLink(p),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildMoodCheckinTile(KPalette p) {
    final mood = _mood;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Container(
        decoration: BoxDecoration(
          color: p.sf.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.ln),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => AppRouter.instance.go(KPage.moodCheckin),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: _toolRow(
                  p: p,
                  icon: Icons.mood_rounded,
                  title: 'Daily Mood Check-in',
                  subtitle: 'Record how you feel today.',
                ),
              ),
            ),
            if (_moodLoaded && mood != null) ...[
              Divider(height: 1, color: p.ln),
              InkWell(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                onTap: () {
                  setState(() => _suggestionsOpen = !_suggestionsOpen);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Text(
                        _moodEmoji[mood.toLowerCase()] ?? '🙂',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Latest: $mood · $_intensity/5',
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'Suggestions',
                        style: TextStyle(
                          color: p.pr,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      AnimatedRotation(
                        turns: _suggestionsOpen ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.expand_more_rounded,
                          color: p.pr,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: _suggestionsOpen
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                        child: WellnessSuggestions(
                          mood: mood,
                          intensity: _intensity,
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _toolRow({
    required KPalette p,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: p.pr.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: p.pr, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(color: p.mu, fontSize: 12),
              ),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: p.mu, size: 22),
      ],
    );
  }

  Widget _wellnessShortcut({
    required KPalette p,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: p.sf.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.ln),
            ),
            child: _toolRow(
              p: p,
              icon: icon,
              title: title,
              subtitle: subtitle,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard(KPalette p) {
    return Material(
      color: p.sf.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => AppRouter.instance.go(KPage.profile),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.ln),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: p.pr.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.person_outline_rounded,
                  color: p.pr,
                  size: 25,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile & Settings',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manage your account and preferences',
                      style: TextStyle(color: p.mu, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.mu),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSafetyLink(KPalette p) {
    return Center(
      child: TextButton.icon(
        onPressed: () => AppRouter.instance.go(KPage.safety),
        icon: Icon(Icons.support_agent_rounded, color: p.pr, size: 19),
        label: Text(
          'I need a person now',
          style: TextStyle(
            color: p.pr,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _SpeechBubbleTailPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;

  const _SpeechBubbleTailPainter({
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close();

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpeechBubbleTailPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}

class _SectionHeading extends StatelessWidget {
  final KPalette p;
  final String title;
  final String? subtitle;

  const _SectionHeading({
    required this.p,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: p.ink,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: TextStyle(color: p.mu, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final fg = filled ? p.pi : p.ink;

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: filled ? BorderSide.none : BorderSide(color: p.ln),
    );

    return Expanded(
      child: SizedBox(
        height: 96,
        child: Material(
          color: filled ? p.pr : p.sf.withValues(alpha: 0.85),
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 8,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 27,
                    color: filled ? p.pi : p.pr,
                  ),
                  const SizedBox(height: 7),
                  Text(
                    label,
                    maxLines: 3,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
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
