import 'dart:async';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../services/safety.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';
import '../widgets/wellness_recommendation_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _orb = OrbController.instance;
  final _speech = stt.SpeechToText();
  final _text = TextEditingController();

  Timer? _timer;

  bool _listening = false;
  bool _speechAvailable = false;
  bool _useText = false;
  bool _hasInput = false;
  bool _hold = false;

  @override
  void initState() {
    super.initState();

    _timer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _animateOrb(),
    );
  }

  void _animateOrb() {
    final target = _listening
        ? 0.30
        : _hold
            ? 0.65
            : 0.0;

    _orb.amp += (target - _orb.amp) * 0.25;
  }

  void _stopListeningState() {
    if (!mounted) return;

    setState(() {
      _listening = false;
    });

    _orb.amp = 0;
    _orb.setMode(OrbMode.idle);
  }

  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stop();
      _stopListeningState();
      return;
    }

    try {
      _speechAvailable = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _stopListeningState();
          }
        },
        onError: (error) {
          _stopListeningState();

          if (mounted) {
            showToast(
              context,
              'Speech recognition error. Please try again.',
            );
          }
        },
      );

      if (!mounted) return;

      if (!_speechAvailable) {
        showToast(
          context,
          'Speech recognition is unavailable. Check microphone permission.',
        );
        return;
      }

      setState(() {
        _useText = false;
        _listening = true;
      });

      _orb.setMode(OrbMode.listen);

      await _speech.listen(
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 10),
        partialResults: true,
        cancelOnError: false,
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
        ),
        onResult: (result) {
          if (!mounted) return;

          final words = result.recognizedWords.trim();

          setState(() {
            _text.value = TextEditingValue(
              text: words,
              selection: TextSelection.collapsed(
                offset: words.length,
              ),
            );
            _hasInput = words.isNotEmpty;
          });

          _orb.amp = 0.8;
        },
      );
    } catch (_) {
      _stopListeningState();

      if (mounted) {
        showToast(
          context,
          'Could not start speech recognition.',
        );
      }
    }
  }

  Future<void> _selectText() async {
    if (_listening) {
      await _speech.stop();
    }

    if (!mounted) return;

    _stopListeningState();

    setState(() {
      _useText = true;
    });
  }

  void _continueTo(KPage page) {
    final message = _text.text.trim();

    if (message.isEmpty) {
      showToast(context, 'Please speak or write something first.');
      return;
    }

    if (SafetyCheck.isHighRisk(message)) {
      AppRouter.instance.go(KPage.safety);
      return;
    }

    AppRouter.instance.pendingVoiceText = message;
    AppRouter.instance.go(page);
  }

  Widget _buildWelcomeMessage(KPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'It’s okay to have a rough moment.',
          style: TextStyle(
            color: p.ink,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Take a breath. You can start wherever you are.',
          style: TextStyle(
            color: p.mu,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildInputCard(KPalette p) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.sf.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.ln),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'How would you like to express yourself?',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'There is no right or wrong way to share.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.mu,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _inputChoiceButton(
                  p: p,
                  icon:
                      _listening ? Icons.stop_rounded : Icons.mic_none_rounded,
                  label: _listening ? 'Stop' : 'Speak',
                  selected: _listening,
                  onTap: _toggleListening,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _inputChoiceButton(
                  p: p,
                  icon: Icons.keyboard_outlined,
                  label: 'Type',
                  selected: _useText,
                  onTap: _selectText,
                ),
              ),
            ],
          ),
          if (_listening) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.graphic_eq_rounded,
                  color: p.pr,
                  size: 19,
                ),
                const SizedBox(width: 7),
                Text(
                  'Kalma is listening...',
                  style: TextStyle(
                    color: p.pr,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
          if (_useText || _hasInput) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _text,
              minLines: 3,
              maxLines: 5,
              onChanged: (value) {
                setState(() {
                  _hasInput = value.trim().isNotEmpty;
                });
              },
              decoration: InputDecoration(
                hintText: 'Write what’s on your mind...',
                hintStyle: TextStyle(
                  color: p.mu,
                  fontSize: 13,
                ),
                filled: true,
                fillColor: p.bg.withValues(alpha: 0.65),
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: p.ln),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: p.ln),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: p.pr,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _inputChoiceButton({
    required KPalette p,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 19),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: p.pr,
        backgroundColor:
            selected ? p.pr.withValues(alpha: 0.10) : Colors.transparent,
        side: BorderSide(
          color: selected ? p.pr : p.ln,
          width: selected ? 1.4 : 1,
        ),
        padding: const EdgeInsets.symmetric(vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
    );
  }

  Widget _buildSectionHeading({
    required KPalette p,
    required String title,
    required String subtitle,
  }) {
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
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color: p.mu,
            fontSize: 12,
          ),
        ),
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
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: p.pr.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    icon,
                    color: p.pr,
                    size: 22,
                  ),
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
                        style: TextStyle(
                          color: p.mu,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: p.mu,
                  size: 22,
                ),
              ],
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
                      style: TextStyle(
                        color: p.mu,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: p.mu,
              ),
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
        icon: Icon(
          Icons.support_agent_rounded,
          color: p.pr,
          size: 19,
        ),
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

  @override
  void dispose() {
    _timer?.cancel();
    _speech.cancel();
    _text.dispose();
    _orb.amp = 0;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final router = AppRouter.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildWelcomeMessage(p),
        const SizedBox(height: 20),
        _buildInputCard(p),
        const SizedBox(height: 25),
        _buildSectionHeading(
          p: p,
          title: 'What would you like help with?',
          subtitle: 'Choose what feels right for you today.',
        ),
        const SizedBox(height: 13),
        KButton(
          'Organize my thoughts',
          () => _continueTo(KPage.linawin),
        ),
        const SizedBox(height: 9),
        KButton(
          'Talk about it',
          () => _continueTo(KPage.chat),
          ghost: true,
        ),
        const SizedBox(height: 9),
        KButton(
          'Help me calm down',
          () => router.go(KPage.sandali),
          ghost: true,
        ),
        const SizedBox(height: 5),
        const Note(
          'You can skip sharing and explore the wellness tools below.',
        ),
        const SizedBox(height: 25),
        _buildSectionHeading(
          p: p,
          title: 'Your Wellness Tools',
          subtitle: 'Small steps to support your emotional well-being.',
        ),
        const SizedBox(height: 13),
        _wellnessShortcut(
          p: p,
          icon: Icons.mood_rounded,
          title: 'Daily Mood Check-in',
          subtitle: 'Record how you feel today.',
          onTap: () => router.go(KPage.moodCheckin),
        ),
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

        // Personalized Wellness Recommendations
        const SizedBox(height: 12),
        const WellnessRecommendationCard(),

        const SizedBox(height: 15),
        _buildProfileCard(p),
        const SizedBox(height: 10),
        _buildSafetyLink(p),
        const SizedBox(height: 8),
      ],
    );
  }
}
