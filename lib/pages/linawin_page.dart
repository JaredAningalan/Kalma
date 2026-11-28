import 'dart:async';

import 'package:flutter/material.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../services/ai_service.dart';
import '../services/safety.dart';
import '../services/voice_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Language detection + local sorting  (UNCHANGED)
// ─────────────────────────────────────────────────────────────────────────────

enum ResponseLanguage {
  english,
  tagalog,
  taglish,
}

typedef Sorted = ({
  List<String> act,
  List<String> later,
  List<String> control,
  ResponseLanguage language,
});

ResponseLanguage detectLanguage(String text) {
  final lower = text.toLowerCase();

  final tagalogWords = RegExp(
    r'\b(ako|ko|akin|mo|ikaw|siya|kami|tayo|sila|'
    r'ang|ng|mga|sa|na|pa|po|opo|'
    r'pero|kasi|dahil|kaya|kapag|kung|'
    r'hindi|di|wala|meron|may|'
    r'naman|lang|talaga|masyado|'
    r'natin|nila|namin|'
    r'gusto|kailangan|nahihirapan|'
    r'nakakapagod|nalulungkot|naiinis|'
    r'natatakot|nag-aalala|'
    r'ginagawa|gagawin|tapusin|'
    r'bukas|mamaya|ngayon|'
    r'sobrang|marami|'
    r'isip|pakiramdam|'
    r'pamilya|kaibigan|trabaho|'
    r'eskwela|paaralan|'
    r'problema|pagsubok|'
    r'mahal|mahirap|madali)\b',
    caseSensitive: false,
  );

  final englishWords = RegExp(
    r'''\b(i|im|i'm|me|my|mine|
    you|your|we|our|they|their|
    the|and|but|because|so|
    is|are|was|were|am|
    have|has|had|
    not|dont|don't|cant|can't|
    will|would|should|could|
    feel|feeling|think|thought|
    stressed|stress|sad|angry|
    worried|anxious|scared|
    overwhelmed|tired|
    school|work|family|friends|
    problem|help|need|want|
    finish|start|study|
    assignments|requirements|
    tomorrow|today|later|
    what|when|where|why|how)\b''',
    caseSensitive: false,
  );

  final tagalogCount = tagalogWords.allMatches(lower).length;
  final englishCount = englishWords.allMatches(lower).length;

  if (tagalogCount == 0 && englishCount == 0) {
    return ResponseLanguage.english;
  }

  if (tagalogCount > 0 && englishCount > 0) {
    if (tagalogCount >= englishCount * 2) {
      return ResponseLanguage.tagalog;
    }

    if (englishCount >= tagalogCount * 2) {
      return ResponseLanguage.english;
    }

    return ResponseLanguage.taglish;
  }

  if (tagalogCount > 0) {
    return ResponseLanguage.tagalog;
  }

  return ResponseLanguage.english;
}

Sorted sortIt(String text) {
  final language = detectLanguage(text);

  final parts = text
      .split(
        RegExp(
          r'[.!?\n;]+|\bpero\b|\bbut\b|\bhowever\b|\btapos\b|\band\b|\bthen\b',
          caseSensitive: false,
        ),
      )
      .map((s) => s.trim())
      .where((s) => s.length > 2)
      .take(8)
      .toList();

  final control = RegExp(
    r'\b(resulta|result|grade|grades|score|scores|'
    r'trapik|traffic|ulan|weather|'
    r'iniisip|tingin|opinion|desisyon|decision|'
    r'ibang tao|other people|others|'
    r'kontrol|control|past|nakaraan)\b',
    caseSensitive: false,
  );

  final later = RegExp(
    r'\b(mamaya|bukas|later|tomorrow|'
    r'sagutin|reply|respond|chat|'
    r'ayusin|notes|someday|'
    r'next week|next month|'
    r'hindi muna|not now|eventually)\b',
    caseSensitive: false,
  );

  final actItems = <String>[];
  final laterItems = <String>[];
  final controlItems = <String>[];

  for (final part in parts) {
    if (control.hasMatch(part)) {
      controlItems.add(part);
    } else if (later.hasMatch(part)) {
      laterItems.add(part);
    } else {
      actItems.add(part);
    }
  }

  return (
    act: actItems,
    later: laterItems,
    control: controlItems,
    language: language,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Design tokens (local to this page)
// ─────────────────────────────────────────────────────────────────────────────

/// Spacing rhythm: 4 / 8 / 12 / 16 / 24.
const double _s1 = 4, _s2 = 8, _s3 = 12, _s4 = 16, _s6 = 24;

/// Minimum touch target (Material 48dp).
const double _minTap = 48;

/// Readable measure on tablets / landscape.
const double _maxW = 560;

/// Conversation starters for the blank-page problem (Taglish on purpose).
const _starters = [
  'I’m overwhelmed by…',
  'Nag-aalala ako sa…',
  'Too many deadlines…',
  'Pagod na ako…',
];

bool _reduceMotion(BuildContext c) => MediaQuery.of(c).disableAnimations;

/// Section dot colours. The first follows the theme's primary; the others are
/// decorative accents (every section also has a title and an item count).
Color _sectionColor(KPalette p, int i) {
  final colors = [
    p.pr,
    const Color(0xFFF0B36E),
    const Color(0xFFB7A8F0),
    const Color(0xFF6ED6BF),
  ];
  return colors[i % colors.length];
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
//
// Three clear phases instead of one long scroll:
//   1. CAPTURE  – voice-first composer (mic hero, starters, text field)
//   2. SORTING  – recap of what you shared + skeleton placeholders
//   3. RESULT   – recap (with Edit) → next step → one-open-at-a-time sections
// ─────────────────────────────────────────────────────────────────────────────

class LinawinPage extends StatefulWidget {
  const LinawinPage({super.key});

  @override
  State<LinawinPage> createState() => _LinawinPageState();
}

class _LinawinPageState extends State<LinawinPage> {
  final _orb = OrbController.instance;
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _voice = VoiceService.instance;
  final _resKey = GlobalKey();

  Timer? _decay;

  bool _listening = false;
  bool _sorting = false;
  bool _showEmptyError = false;

  String _speechBase = '';

  SortResult? _res;
  bool _usedFallback = false;
  int _openIdx = 0;

  @override
  void initState() {
    super.initState();
    _voice.transcribing.addListener(_onTranscribing);

    final initialText = AppRouter.instance.pendingVoiceText;

    if (initialText != null && initialText.trim().isNotEmpty) {
      _text.text = initialText.trim();

      AppRouter.instance.pendingVoiceText = null;
    }

    _decay = Timer.periodic(
      const Duration(milliseconds: 60),
      (_) => _orb.amp *= 0.9,
    );
  }

  bool get _transcribing => _voice.transcribing.value;

  void _onTranscribing() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleTalk() async {
    if (_sorting) return;

    if (_transcribing) {
      await _voice.cancelListening();
      _endTalk();
      return;
    }

    if (_listening) {
      await _voice.stopListening();
      return;
    }

    _speechBase = _text.text.trim();

    final started = await _voice.listen(
      onPartial: (words) {
        if (!mounted) return;
        setState(() {
          _showEmptyError = false;
          _text.text = _speechBase.isEmpty
              ? words
              : words.isEmpty
                  ? _speechBase
                  : '$_speechBase $words';
          _text.selection = TextSelection.collapsed(offset: _text.text.length);
        });
        _orb.amp = 0.8;
      },
      onFinal: (_) {},
      onStopped: _endTalk,
      onError: (e) {
        if (!mounted) return;
        final err = e.toLowerCase();
        if (err.contains('no_match') || err.contains('timeout')) return;

        debugPrint('Linawin voice error: $e');
        showToast(
          context,
          err.contains('permission')
              ? 'Microphone permission is needed. You can type instead.'
              : err.contains('transcription')
                  ? 'I couldn’t catch that. Check your connection and '
                      'try again, or type instead.'
                  : 'Voice input had a problem. You can type instead.',
        );
      },
      pauseFor: const Duration(seconds: 4),
    );

    if (!mounted) return;

    if (!started) {
      showToast(context, 'Voice input is not available. You can type instead.');
      return;
    }

    setState(() {
      _listening = true;
      _res = null;
    });
    _orb.setMode(OrbMode.listen);
  }

  void _endTalk() {
    if (!mounted || !_listening) return;

    setState(() {
      _listening = false;
    });

    _orb.setMode(OrbMode.clear);
  }

  SortResult _localFallback(String text) {
    final r = sortIt(text);
    final tl = r.language == ResponseLanguage.tagalog;
    final sections = <SortSection>[
      if (r.act.isNotEmpty)
        SortSection(
          title: tl ? 'Kaya kong gawin ngayon' : 'What I can do now',
          kind: 'list',
          items: r.act.take(4).toList(),
        ),
      if (r.later.isNotEmpty)
        SortSection(
          title: tl ? 'Puwedeng mamaya' : 'What can wait',
          kind: 'list',
          items: r.later.take(4).toList(),
        ),
      if (r.control.isNotEmpty)
        SortSection(
          title: tl ? 'Hindi ko kontrolado' : 'Outside my control',
          kind: 'list',
          items: r.control.take(4).toList(),
        ),
    ];
    return SortResult(
      summary: tl
          ? 'Hindi ako makakonekta sa AI ngayon, kaya ito ay simpleng pag-aayos lang.'
          : 'I could not reach the AI right now, so this is a simple sort.',
      sections: sections,
      nextStep: '',
    );
  }

  Future<void> _sort() async {
    if (_sorting) return;

    final text = _text.text.trim();

    // Inline error next to the field (shown on submit, not while typing).
    if (text.isEmpty) {
      setState(() => _showEmptyError = true);
      _focus.requestFocus();
      return;
    }

    FocusScope.of(context).unfocus();

    await _voice.cancelListening();
    if (!mounted) return;

    _voice.noteUserText(text);

    if (SafetyCheck.isHighRisk(text)) {
      AppRouter.instance.go(KPage.safety);
      return;
    }

    setState(() {
      _listening = false;
      _sorting = true;
      _showEmptyError = false;
      _res = null;
      _usedFallback = false;
    });
    _orb.setMode(OrbMode.think);

    SortResult result;
    var fallback = false;

    try {
      result = await AiService.instance.sortThoughts(text);
    } on AiUnavailable {
      result = _localFallback(text);
      fallback = true;
    }

    if (!mounted) return;

    if (result.crisis) {
      AppRouter.instance.go(KPage.safety);
      return;
    }

    _orb.setMode(OrbMode.clear);

    setState(() {
      _res = result;
      _usedFallback = fallback;
      _sorting = false;
      _openIdx = 0;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _resKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: _reduceMotion(ctx)
              ? Duration.zero
              : const Duration(milliseconds: 400),
          alignment: 0.1,
        );
      }
    });
  }

  /// Back from RESULT to CAPTURE. The text is kept (no re-typing).
  void _edit() {
    setState(() {
      _res = null;
      _usedFallback = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _useStarter(String starter) {
    final t = '$starter ';
    setState(() {
      _text.text = t;
      _text.selection = TextSelection.collapsed(offset: t.length);
      _showEmptyError = false;
    });
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _voice.transcribing.removeListener(_onTranscribing);
    _decay?.cancel();
    _voice.cancelListening();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final router = AppRouter.instance;
    final res = _res;
    final capturing = res == null && !_sorting;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxW),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const StepBar(2),
            const H1('Let’s untangle what’s on your mind.'),
            const Sub(
              'Talk or type, whichever feels easier. '
              'Tagalog, English, or Taglish.',
            ),
            const SizedBox(height: _s4),

            // Phase 1: capture  |  Phases 2–3: recap of what was shared
            if (capturing)
              _buildComposer(p)
            else
              _RecapCard(
                text: _text.text.trim(),
                onEdit: _sorting ? null : _edit,
              ),

            // Phase 2: sorting
            if (_sorting) ...[
              const SizedBox(height: _s4),
              const _SortingSkeleton(),
            ],

            // Phase 3: result
            if (res != null && !_sorting) _buildResults(p, res, router),

            const SizedBox(height: _s6),
            BtnRow(
              KButton(
                'Back',
                () => router.go(KPage.sandali),
                ghost: true,
              ),
              KButton(
                'Chat instead',
                () => router.go(KPage.chat),
                ghost: true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(KPalette p) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Voice-first hero
          Center(
            child: _VoiceHero(
              listening: _listening,
              transcribing: _transcribing,
              enabled: !_sorting,
              hasText: _text.text.trim().isNotEmpty,
              onTap: _toggleTalk,
            ),
          ),
          const SizedBox(height: _s4),
          const _OrDivider(),
          const SizedBox(height: _s4),

          // Visible label + field
          Text(
            'Your thoughts',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const SizedBox(height: _s2),
          TextField(
            controller: _text,
            focusNode: _focus,
            minLines: 3,
            maxLines: 8,
            enabled: !_sorting && !_listening,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(fontSize: 16, height: 1.4, color: p.ink),
            onChanged: (v) => setState(() {
              if (v.trim().isNotEmpty) _showEmptyError = false;
            }),
            decoration: kInput(
              context,
              'Everything feels like too much because…',
            ).copyWith(
              errorText: _showEmptyError
                  ? 'Write or say a few words first, so I have '
                      'something to sort.'
                  : null,
            ),
          ),

          // Starters only while the page is blank (no extra label line,
          // so there is no dead space between the field and the chips)
          if (_text.text.trim().isEmpty && !_listening) ...[
            const SizedBox(height: _s2),
            Semantics(
              container: true,
              label: 'Suggestions to start with',
              child: Wrap(
                spacing: _s2,
                runSpacing: _s2,
                children: [
                  for (final s in _starters)
                    _StarterChip(label: s, onTap: () => _useStarter(s)),
                ],
              ),
            ),
          ],

          const SizedBox(height: _s4),
          KButton('Help me sort this out', _sort),
        ],
      ),
    );
  }

  Widget _buildResults(KPalette p, SortResult res, AppRouter router) {
    return _FadeIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: _s6),

          // Header row: title + offline chip (liveRegion announces arrival)
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    'Here is what I’m noticing',
                    key: _resKey,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
              ),
              if (_usedFallback) ...[
                const SizedBox(width: _s2),
                const _OfflineChip(),
              ],
            ],
          ),
          if (res.summary.isNotEmpty) ...[
            const SizedBox(height: _s2),
            Sub(res.summary),
          ],

          // Answer first
          if (res.nextStep.isNotEmpty) ...[
            const SizedBox(height: _s3),
            _NextStepCard(text: res.nextStep),
          ],

          const SizedBox(height: _s1),
          for (var i = 0; i < res.sections.length; i++)
            _Way(
              color: _sectionColor(p, i),
              section: res.sections[i],
              open: _openIdx == i,
              onToggle: () => setState(() => _openIdx = _openIdx == i ? -1 : i),
            ),

          const SizedBox(height: _s2),
          Sub(
            _usedFallback
                ? 'Offline mode: try again later for a fuller breakdown.'
                : 'These are suggestions to help you reflect. You decide '
                    'what fits you.',
          ),
          const SizedBox(height: _s4),
          KButton('Continue to Kasama', () => router.go(KPage.kasama)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Components
// ─────────────────────────────────────────────────────────────────────────────

/// Large mic button with a status label. 72dp circle, ripple while listening,
/// progress ring while transcribing. State is carried by icon + label + fill,
/// never colour alone.
class _VoiceHero extends StatelessWidget {
  final bool listening;
  final bool transcribing;
  final bool enabled;
  final bool hasText;
  final VoidCallback onTap;

  const _VoiceHero({
    required this.listening,
    required this.transcribing,
    required this.enabled,
    required this.hasText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final active = listening || transcribing;

    final label = transcribing
        ? 'Transcribing your voice… tap to cancel'
        : listening
            ? 'Listening… tap to stop'
            : hasText
                ? 'Add more by voice'
                : 'Tap to talk';
    final semanticLabel = transcribing
        ? 'Cancel transcription'
        : listening
            ? 'Stop talking'
            : 'Talk instead of typing';
    final icon = transcribing
        ? Icons.close_rounded
        : listening
            ? Icons.stop_rounded
            : Icons.mic_rounded;

    final fill = active && enabled ? p.pr : p.soft;
    final fg = !enabled
        ? p.mu
        : active
            ? p.pi
            : p.pr;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 96,
          height: 96,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (listening) _Ripple(color: p.pr, size: 72),
              if (transcribing)
                SizedBox(
                  width: 86,
                  height: 86,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: p.pr,
                  ),
                ),
              Semantics(
                button: true,
                enabled: enabled,
                label: semanticLabel,
                excludeSemantics: true,
                onTap: enabled ? onTap : null,
                child: Material(
                  color: fill,
                  shape: CircleBorder(
                    side: BorderSide(color: enabled ? p.pr : p.ln, width: 2),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: enabled ? onTap : null,
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: Icon(icon, size: 32, color: fg),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: _s2),
        Semantics(
          liveRegion: true,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// Expanding ring behind the mic while listening. Static when motion is off.
class _Ripple extends StatefulWidget {
  final Color color;
  final double size;

  const _Ripple({required this.color, required this.size});

  @override
  State<_Ripple> createState() => _RippleState();
}

class _RippleState extends State<_Ripple> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _ring() => Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      );

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) {
      return Transform.scale(
        scale: 1.2,
        child: Opacity(opacity: 0.18, child: _ring()),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return Transform.scale(
          scale: 1 + 0.3 * t,
          child: Opacity(opacity: 0.35 * (1 - t), child: _ring()),
        );
      },
    );
  }
}

/// "—— or type ——" separator.
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return ExcludeSemantics(
      child: Row(
        children: [
          Expanded(child: Divider(height: 1, thickness: 1, color: p.ln)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _s3),
            child: Text('or type', style: TextStyle(fontSize: 13, color: p.mu)),
          ),
          Expanded(child: Divider(height: 1, thickness: 1, color: p.ln)),
        ],
      ),
    );
  }
}

/// Tappable conversation starter.
class _StarterChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _StarterChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return Semantics(
      button: true,
      label: 'Start with: $label',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: p.soft,
        shape: StadiumBorder(side: BorderSide(color: p.ln)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(fontSize: 14, color: p.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Read-only recap of what the person shared, with an Edit escape route.
/// Long text collapses to 3 lines and can be expanded (no hard truncation).
class _RecapCard extends StatefulWidget {
  final String text;
  final VoidCallback? onEdit;

  const _RecapCard({required this.text, required this.onEdit});

  @override
  State<_RecapCard> createState() => _RecapCardState();
}

class _RecapCardState extends State<_RecapCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final long =
        widget.text.length > 140 || '\n'.allMatches(widget.text).length >= 3;

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: CardTitle('What you shared')),
              if (widget.onEdit != null)
                _InlineAction(
                  icon: Icons.edit_outlined,
                  label: 'Edit',
                  semanticLabel: 'Edit what you shared',
                  onTap: widget.onEdit!,
                ),
            ],
          ),
          const SizedBox(height: _s1),
          Text(
            widget.text,
            maxLines: _expanded || !long ? null : 3,
            overflow: _expanded || !long ? null : TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, height: 1.5, color: p.ink),
          ),
          if (long)
            Align(
              alignment: Alignment.centerLeft,
              child: _InlineAction(
                icon: _expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                label: _expanded ? 'Show less' : 'Show more',
                onTap: () => setState(() => _expanded = !_expanded),
              ),
            ),
        ],
      ),
    );
  }
}

/// Text-style action with a 48dp hit area.
class _InlineAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? semanticLabel;
  final VoidCallback onTap;

  const _InlineAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _minTap,
            minWidth: _minTap,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _s2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: p.pr),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.pr,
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

/// Highlighted "one small step" card shown before the detailed sections.
class _NextStepCard extends StatelessWidget {
  final String text;

  const _NextStepCard({required this.text});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Container(
      padding: const EdgeInsets.all(_s4),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.pr, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.flag_outlined, size: 22, color: p.pr),
            ),
          ),
          const SizedBox(width: _s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CardTitle('One small step'),
                const SizedBox(height: _s1),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: p.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Accordion section (one open at a time, controlled by the page). Header is
/// a 48dp target and exposes expanded state; the count is a non-colour cue.
class _Way extends StatelessWidget {
  final Color color;
  final SortSection section;
  final bool open;
  final VoidCallback onToggle;

  const _Way({
    required this.color,
    required this.section,
    required this.open,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final reduce = _reduceMotion(context);
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 200);
    final count = section.kind == 'text' ? null : section.items.length;

    final header = Semantics(
      button: true,
      expanded: open,
      label: count == null
          ? section.title
          : '${section.title}, $count ${count == 1 ? 'item' : 'items'}',
      excludeSemantics: true,
      onTap: onToggle,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _minTap),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(right: _s3),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              Expanded(child: CardTitle(section.title)),
              if (count != null) ...[
                const SizedBox(width: _s2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _s2,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: p.soft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: _s1),
              AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: dur,
                child: Icon(
                  Icons.expand_more_rounded,
                  size: 24,
                  color: p.mu,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final body = Padding(
      padding: const EdgeInsets.only(left: 22, top: _s1, bottom: _s2),
      child: section.kind == 'text'
          ? Text(
              section.items.join(' '),
              style: TextStyle(fontSize: 14, height: 1.5, color: p.ink),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in section.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: _s2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8, right: _s2),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            item,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: p.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          AnimatedSize(
            duration: dur,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open ? body : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Small status chip shown when the local (offline) sort was used.
class _OfflineChip extends StatelessWidget {
  const _OfflineChip();

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: _s3, vertical: 6),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.ln),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(Icons.cloud_off_rounded, size: 14, color: p.mu),
          ),
          const SizedBox(width: 6),
          Text(
            'Offline sort',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Placeholder cards shown while sorting, so the layout doesn't jump when the
/// real result arrives.
class _SortingSkeleton extends StatelessWidget {
  const _SortingSkeleton();

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    Widget line(double factor, {double h = 12}) => Padding(
          padding: const EdgeInsets.only(bottom: _s2),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: factor,
            child: Container(
              height: h,
              decoration: BoxDecoration(
                color: p.ln,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        );

    Widget card(List<double> widths) => Container(
          margin: const EdgeInsets.only(bottom: _s3),
          padding: const EdgeInsets.all(_s4),
          decoration: BoxDecoration(
            color: p.sf,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.ln),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              line(0.4, h: 14),
              const SizedBox(height: _s1),
              for (final w in widths) line(w),
            ],
          ),
        );

    return Semantics(
      liveRegion: true,
      label: 'Taking a moment to organize your thoughts',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Sub('Taking a moment to organize your thoughts...'),
          const SizedBox(height: _s3),
          ExcludeSemantics(
            child: _Pulse(
              child: Column(
                children: [
                  card([0.9, 0.7]),
                  card([0.8, 0.6, 0.5]),
                  card([0.85, 0.55]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gentle opacity pulse. Static when the user has reduced motion enabled.
class _Pulse extends StatefulWidget {
  final Widget child;

  const _Pulse({required this.child});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Animation<double> _opacity = Tween<double>(begin: 0.45, end: 1)
      .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) return widget.child;
    return FadeTransition(opacity: _opacity, child: widget.child);
  }
}

/// One-shot fade + slight rise when results appear.
class _FadeIn extends StatelessWidget {
  final Widget child;

  const _FadeIn({required this.child});

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, v, ch) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 10), child: ch),
      ),
      child: child,
    );
  }
}
