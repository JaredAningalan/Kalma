import 'package:flutter/material.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../services/safety.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _orb = OrbController.instance;
  final _text = TextEditingController();

  final List<({String text, bool me})> _msgs = [
    (
      text: 'Hi. I’m here with you. What has this moment been like?',
      me: false,
    ),
    (
      text: 'I feel overwhelmed and I don’t know where to start.',
      me: true,
    ),
    (
      text:
          'That sounds like a lot to hold at once. What’s one thing that feels heaviest?',
      me: false,
    ),
  ];

  @override
  void initState() {
    super.initState();

    // Receive typed text or speech transcript from the homepage.
    final initialText = AppRouter.instance.pendingVoiceText;

    if (initialText != null && initialText.trim().isNotEmpty) {
      _text.text = initialText.trim();

      // Place the cursor at the end of the received text.
      _text.selection = TextSelection.collapsed(
        offset: _text.text.length,
      );

      // Clear the pending message after receiving it.
      AppRouter.instance.pendingVoiceText = null;
    }
  }

  // Phase 1: Predefined supportive response.
  // Phase 2: Replace with an AI-powered response.
  String _reply(String message) {
    return 'Salamat sa pagbabahagi. '
        'Gusto mo bang pag-usapan ang pinakamabigat na bahagi?';
  }

  void _send() {
    final v = _text.text.trim();

    if (v.isEmpty) return;

    // Check for high-risk content before continuing.
    if (SafetyCheck.isHighRisk(v)) {
      AppRouter.instance.go(KPage.safety);
      return;
    }

    setState(() {
      _msgs.add((text: v, me: true));
    });

    _text.clear();

    _orb.setMode(OrbMode.think);

    Future<void>.delayed(
      const Duration(milliseconds: 900),
      () {
        if (!mounted) return;

        setState(() {
          _msgs.add((text: _reply(v), me: false));
        });

        _orb.setMode(OrbMode.speak);
      },
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const H1('I’m listening.'),
        const Sub(
          'Say as much or as little as you want.',
        ),
        const SizedBox(height: 14),
        for (final m in _msgs)
          Align(
            alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: const BoxConstraints(
                maxWidth: 340,
              ),
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: m.me ? p.pr : p.sf,
                border: Border.all(
                  color: m.me ? p.pr : p.ln,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                m.text,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: m.me ? p.pi : p.ink,
                ),
              ),
            ),
          ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                style: TextStyle(
                  fontSize: 15,
                  color: p.ink,
                ),
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: kInput(
                  context,
                  'Type what’s on your mind…',
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 88,
              child: KButton('Send', _send),
            ),
          ],
        ),
        const Note(
          'Kalma is a support tool, not therapy. '
          'It doesn’t diagnose or replace professional help.',
        ),
        KLink(
          'I need a person now',
          () => AppRouter.instance.go(KPage.safety),
        ),
      ],
    );
  }
}
