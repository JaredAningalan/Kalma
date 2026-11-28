import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../services/ai_service.dart';
import '../services/safety.dart';
import '../services/voice_service.dart';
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
  final _voice = VoiceService.instance;
  final _text = TextEditingController();

  late final AiChatSession _chat;

  bool _isSending = false;
  bool _speakReplies = true;
  bool _voiceMode = false;
  bool _listening = false;
  bool _speaking = false;

  int _micErrors = 0;
  int _emptyTurns = 0;

  final List<({String text, bool me})> _msgs = [];

  static const Duration _minimumPreparingDuration =
      Duration(milliseconds: 1500);

  static const Duration _minimumMutedRespondingDuration = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();

    _orb.setMode(OrbMode.idle);

    _chat = AiService.instance.startChat();
    _voice.transcribing.addListener(_onTranscribing);

    final initialText = AppRouter.instance.pendingVoiceText;
    if (initialText != null && initialText.trim().isNotEmpty) {
      _text.text = initialText.trim();
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
      AppRouter.instance.pendingVoiceText = null;
    }

    if (AppRouter.instance.startChatInVoiceMode) {
      AppRouter.instance.startChatInVoiceMode = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _toggleVoiceMode();
      });
    }
  }

  bool get _transcribing => _voice.transcribing.value;

  void _onTranscribing() {
    if (mounted) setState(() {});
  }

  Future<void> _keepPreparingVisible(DateTime startedAt) async {
    final elapsed = DateTime.now().difference(startedAt);
    final remaining = _minimumPreparingDuration - elapsed;

    if (remaining > Duration.zero) {
      await Future.delayed(remaining);
    }
  }

  Future<void> _goSafety() async {
    _voiceMode = false;
    await _voice.cancelListening();
    await _voice.stopSpeaking();

    if (!mounted) return;

    AppRouter.instance.go(KPage.safety);
  }

  Future<void> _send([String? override]) async {
    final v = (override ?? _text.text).trim();
    if (v.isEmpty || _isSending) return;

    if (SafetyCheck.isHighRisk(v)) {
      await _goSafety();
      return;
    }

    _voice.noteUserText(v);

    setState(() {
      _msgs.add((text: v, me: true));
      _isSending = true;
    });

    _text.clear();

    final preparingStartedAt = DateTime.now();
    _orb.setMode(OrbMode.think);

    String? spoken;

    try {
      final reply = await _chat.send(v);

      if (!mounted) return;

      if (reply.crisis) {
        await _goSafety();
        return;
      }

      await _keepPreparingVisible(preparingStartedAt);

      if (!mounted) return;

      setState(() => _msgs.add((text: reply.text, me: false)));
      spoken = reply.text;
    } on AiUnavailable {
      await _keepPreparingVisible(preparingStartedAt);

      if (!mounted) return;

      final detail = kDebugMode && AiService.lastError != null
          ? '\n\n[debug] ${AiService.lastError}'
          : '';

      setState(() {
        _msgs.add((
          text: 'Hindi ako makakonekta sa ngayon. '
              'Subukan natin ulit mamaya.$detail',
          me: false,
        ));
        _voiceMode = false;
      });
    } catch (_) {
      await _keepPreparingVisible(preparingStartedAt);

      if (!mounted) return;

      setState(() {
        _msgs.add((
          text: 'Something went wrong. Please try again.',
          me: false,
        ));
        _voiceMode = false;
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }

    if (!mounted) return;

    if (spoken == null) {
      _orb.setMode(OrbMode.idle);
      return;
    }

    if (_speakReplies) {
      await _speak(spoken);
    } else {
      _orb.setMode(OrbMode.speak);
      await Future.delayed(_minimumMutedRespondingDuration);
    }

    if (!mounted) return;

    if (_voiceMode) {
      if (!_listening && !_isSending) {
        _listenOnce();
      }
    } else {
      _orb.setMode(OrbMode.idle);
    }
  }

  Future<void> _speak(String text) async {
    if (!mounted) return;

    setState(() => _speaking = true);
    _orb.setMode(OrbMode.speak);

    await _voice.speak(text);

    if (!mounted) return;

    setState(() => _speaking = false);
  }

  Future<void> _listenOnce() async {
    if (!mounted || _listening || _isSending) return;

    setState(() {
      _listening = true;
      _speaking = false;
    });

    _orb.setMode(OrbMode.listen);

    final started = await _voice.listen(
      pauseFor: const Duration(seconds: 8),
      onPartial: (t) {
        if (!mounted) return;

        _text.text = t;
        _text.selection = TextSelection.collapsed(offset: t.length);
        _orb.amp = 0.8;
      },
      onFinal: (t) {
        if (!mounted) return;

        setState(() => _listening = false);

        final transcript = t.trim();

        if (transcript.isNotEmpty) {
          _micErrors = 0;
          _emptyTurns = 0;
          _text.clear();
          _send(transcript);
        } else if (_voiceMode) {
          _emptyTurns++;

          if (_emptyTurns >= 3) {
            _endVoiceAfterSilence();
          } else {
            Future.delayed(const Duration(milliseconds: 1000), () {
              if (mounted && _voiceMode && !_isSending && !_listening) {
                _listenOnce();
              }
            });
          }
        } else {
          _text.clear();
          _orb.setMode(OrbMode.idle);
        }
      },
      onStopped: () {},
      onError: (e) {
        final error = e.toLowerCase();
        final benign = error.contains('no_match') || error.contains('timeout');

        if (benign || !mounted) return;

        debugPrint('Mic error: $e');
        _micErrors++;

        final fatal = error.contains('permission') ||
            error.contains('not_available') ||
            error.contains('not available');

        final transcriptionFailed = error.contains('transcription');

        if (transcriptionFailed && !fatal && _micErrors < 3 && _voiceMode) {
          showToast(
            context,
            'I couldn’t catch that. Check your connection and try again.',
          );
          return;
        }

        if (fatal || _micErrors >= 3 || !_voiceMode) {
          _micErrors = 0;

          setState(() {
            _voiceMode = false;
            _listening = false;
          });

          _orb.setMode(OrbMode.idle);

          showToast(
            context,
            fatal
                ? 'Microphone is not available. Check the app permission, '
                    'or type instead.'
                : transcriptionFailed
                    ? 'I could not understand that. Check your internet '
                        'connection, or type instead.'
                    : 'The microphone had a problem. Please try again, '
                        'or type instead.',
          );
        }
      },
    );

    if (!mounted) return;

    if (!started) {
      setState(() {
        _listening = false;
        _voiceMode = false;
      });

      _orb.setMode(OrbMode.idle);

      showToast(
        context,
        'Voice input could not start. You can type instead.',
      );
    }
  }

  void _endVoiceAfterSilence() {
    _emptyTurns = 0;

    setState(() {
      _voiceMode = false;
      _listening = false;
    });

    _orb.setMode(OrbMode.idle);

    showToast(
      context,
      _voice.lastTurnSilent
          ? 'I cannot pick up any sound from the microphone. Check that '
              'Kalma and the Google app have microphone permission, and that '
              'no other app is using the mic.'
          : 'I did not catch anything. Tap the mic when you are ready.',
    );
  }

  Future<void> _toggleMic() => _toggleVoiceMode();

  Future<void> _toggleVoiceMode() async {
    if (_voiceMode) {
      setState(() => _voiceMode = false);

      await _voice.cancelListening();
      await _voice.stopSpeaking();

      if (mounted) {
        setState(() {
          _listening = false;
          _speaking = false;
        });

        _orb.setMode(OrbMode.idle);
      }

      return;
    }

    _emptyTurns = 0;
    _micErrors = 0;

    setState(() => _voiceMode = true);

    _listenOnce();
  }

  @override
  void dispose() {
    _voice.transcribing.removeListener(_onTranscribing);
    _voiceMode = false;
    _voice.cancelListening();
    _voice.stopSpeaking();
    _text.dispose();
    super.dispose();
  }

  String get _status {
    if (_transcribing) return 'Transcribing…';
    if (_listening) return 'Listening…';
    if (_isSending) return 'Kalma is thinking…';
    if (_speaking) return 'Kalma is speaking…';
    if (_voiceMode) return 'Voice conversation on';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const H1('I’m listening.'),
        const Sub('Say as much or as little as you want.'),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: KButton(
                _voiceMode ? 'End voice conversation' : 'Talk with voice',
                _toggleVoiceMode,
                ghost: !_voiceMode,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: _speakReplies ? 'Mute replies' : 'Read replies aloud',
              onPressed: () {
                setState(() => _speakReplies = !_speakReplies);
                if (!_speakReplies) _voice.stopSpeaking();
              },
              icon: Icon(
                _speakReplies
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                color: p.pr,
              ),
            ),
          ],
        ),
        if (_status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Center(
              child: Text(
                _status,
                style: TextStyle(color: p.mu, fontSize: 12),
              ),
            ),
          ),
        const SizedBox(height: 12),
        for (final m in _msgs)
          Align(
            alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 340),
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: m.me ? p.pr : p.sf,
                border: Border.all(color: m.me ? p.pr : p.ln),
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
                enabled: !_isSending && !_listening,
                style: TextStyle(fontSize: 15, color: p.ink),
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: kInput(context, 'Type what’s on your mind…'),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filledTonal(
              tooltip:
                  _voiceMode ? 'End voice conversation' : 'Talk with voice',
              onPressed: (_isSending && !_voiceMode) ? null : _toggleMic,
              icon: Icon(
                _voiceMode ? Icons.stop_rounded : Icons.mic_rounded,
              ),
            ),
            const SizedBox(width: 4),
            SizedBox(
              width: 80,
              child: KButton(_isSending ? '...' : 'Send', () => _send()),
            ),
          ],
        ),
        const Note(
          'Kalma is a support tool, not therapy. '
          'It doesn’t diagnose or replace professional help.',
        ),
        KLink('I need a person now', _goSafety),
      ],
    );
  }
}
