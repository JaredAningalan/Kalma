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

  // UI-only state (no effect on chat / voice logic).
  bool _inputFocused = false;
  final GlobalKey _endKey = GlobalKey();
  String _lastRenderKey = '';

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

  // ===========================================================================
  // UI
  // ===========================================================================

  Duration _dur(int ms) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: ms);

  /// Keeps the newest message, the typing bubble and the composer in view.
  void _scrollToEndOnChange() {
    final key = '${_msgs.length}-$_isSending';
    if (key == _lastRenderKey) return;

    final isFirstBuild = _lastRenderKey.isEmpty;
    _lastRenderKey = key;
    if (isFirstBuild) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _endKey.currentContext;
      if (!mounted || ctx == null) return;

      Scrollable.ensureVisible(
        ctx,
        duration: _dur(250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Widget _avatar(KPalette p) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(color: p.soft, shape: BoxShape.circle),
      child: ExcludeSemantics(
        child: Icon(Icons.spa_rounded, size: 17, color: p.pr),
      ),
    );
  }

  Widget _bubble(KPalette p, ({String text, bool me}) m, double maxWidth) {
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: m.me ? p.pr : p.sf,
        border: Border.all(color: m.me ? p.pr : p.ln),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(m.me ? 20 : 6),
          bottomRight: Radius.circular(m.me ? 6 : 20),
        ),
      ),
      child: SelectableText(
        m.text,
        style: TextStyle(
          fontSize: 16,
          height: 1.5,
          color: m.me ? p.pi : p.ink,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        container: true,
        label: m.me ? 'You said' : 'Kalma said',
        child: Row(
          mainAxisAlignment:
              m.me ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!m.me) ...[
              _avatar(p),
              const SizedBox(width: 8),
            ],
            Flexible(child: bubble),
          ],
        ),
      ),
    );
  }

  Widget _typingBubble(KPalette p) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _avatar(p),
          const SizedBox(width: 8),
          ExcludeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: p.sf,
                border: Border.all(color: p.ln),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(6),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: _TypingDots(color: p.mu),
            ),
          ),
        ],
      ),
    );
  }

  /// One control for the whole voice conversation: starts / ends it and
  /// carries the live status (replaces the old tiny 12px status line).
  Widget _voiceBar(KPalette p) {
    final active = _voiceMode;
    final status = _status;
    final enabled = !(_isSending && !_voiceMode);

    return AnimatedContainer(
      duration: _dur(200),
      decoration: BoxDecoration(
        color: active ? p.soft : p.sf,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: active ? p.pr : p.ln,
          width: active ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: enabled ? _toggleVoiceMode : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: _dur(200),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: active ? p.pr : p.soft,
                      shape: BoxShape.circle,
                    ),
                    child: ExcludeSemantics(
                      child: Icon(
                        active ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 22,
                        color: active ? p.pi : p.pr,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          active ? 'End voice conversation' : 'Talk with voice',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: enabled ? p.ink : p.mu,
                          ),
                        ),
                        AnimatedSize(
                          duration: _dur(200),
                          alignment: Alignment.topLeft,
                          child: status.isEmpty
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  // One polite live region for status changes.
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: p.mu,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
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

  Widget _muteButton(KPalette p) {
    final message = _speakReplies ? 'Mute replies' : 'Read replies aloud';

    return Tooltip(
      message: message,
      child: Material(
        color: p.sf,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.ln),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            setState(() => _speakReplies = !_speakReplies);
            if (!_speakReplies) _voice.stopSpeaking();
          },
          child: SizedBox(
            width: 60,
            child: Center(
              child: Icon(
                _speakReplies
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                size: 26,
                color: _speakReplies ? p.pr : p.mu,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _composer(KPalette p) {
    return AnimatedContainer(
      duration: _dur(150),
      padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
      decoration: BoxDecoration(
        color: p.sf,
        borderRadius: BorderRadius.circular(28),
        // Visible focus ring.
        border: Border.all(
          color: _inputFocused ? p.pr : p.ln,
          width: _inputFocused ? 2 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) {
                if (mounted) setState(() => _inputFocused = focused);
              },
              child: TextField(
                controller: _text,
                enabled: !_isSending && !_listening,
                style: TextStyle(fontSize: 16, height: 1.4, color: p.ink),
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'Type what’s on your mind…',
                  hintStyle: TextStyle(fontSize: 16, color: p.mu),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _text,
            builder: (context, value, _) {
              final canSend = value.text.trim().isNotEmpty && !_isSending;

              return IconButton.filled(
                tooltip: 'Send',
                onPressed: canSend ? () => _send() : null,
                style: IconButton.styleFrom(
                  fixedSize: const Size(48, 48),
                  backgroundColor: p.pr,
                  foregroundColor: p.pi,
                  disabledBackgroundColor: _isSending ? p.pr : p.soft,
                  disabledForegroundColor: _isSending ? p.pi : p.mu,
                ),
                icon: _isSending
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: p.pi,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final maxBubble =
        (MediaQuery.sizeOf(context).width * 0.8).clamp(240.0, 520.0).toDouble();

    _scrollToEndOnChange();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const H1('I’m listening.'),
        const SizedBox(height: 4),
        const Sub('Say as much or as little as you want.'),
        const SizedBox(height: 20),
        for (final m in _msgs) _bubble(p, m, maxBubble),
        if (_isSending) _typingBubble(p),
        if (_msgs.isNotEmpty || _isSending) const SizedBox(height: 4),
        // Voice + mute
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _voiceBar(p)),
              const SizedBox(width: 8),
              _muteButton(p),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _composer(p),
        const SizedBox(height: 14),
        const Center(
          child: Note(
            'Kalma is a support tool, not therapy. '
            'It doesn’t diagnose or replace professional help.',
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _goSafety,
          icon: const Icon(Icons.support_agent_rounded),
          label: const Text('I need a person now'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: p.pr,
            side: BorderSide(color: p.pr, width: 1.5),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          ),
        ),
        SizedBox(key: _endKey, height: 16),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Typing indicator: three softly pulsing dots (static when reduced motion).
// -----------------------------------------------------------------------------

class _TypingDots extends StatefulWidget {
  final Color color;

  const _TypingDots({required this.color});

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);

    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 8,
                height: 8,
                margin: EdgeInsets.only(right: i == 2 ? 0 : 5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(
                    alpha: reduce ? 0.7 : _opacity(i),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  double _opacity(int i) {
    final v = (_c.value - i * 0.18) % 1.0;
    final tri = v < 0.5 ? v * 2 : (1 - v) * 2;
    return 0.3 + 0.7 * tri;
  }
}
