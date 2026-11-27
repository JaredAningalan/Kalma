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

class LinawinPage extends StatefulWidget {
  const LinawinPage({super.key});

  @override
  State<LinawinPage> createState() => _LinawinPageState();
}

class _LinawinPageState extends State<LinawinPage> {
  final _orb = OrbController.instance;
  final _text = TextEditingController();
  final _voice = VoiceService.instance;
  final _resKey = GlobalKey();

  Timer? _decay;

  bool _listening = false;
  bool _sorting = false;

  String _speechBase = '';

  SortResult? _res;
  bool _usedFallback = false;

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
          _text.text = _speechBase.isEmpty
              ? words
              : words.isEmpty
                  ? _speechBase
                  : '$_speechBase $words';
          _text.selection =
              TextSelection.collapsed(offset: _text.text.length);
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

    if (text.isEmpty) {
      showToast(context, 'Please share what is on your mind first.');
      return;
    }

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
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _resKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 400),
          alignment: 0.1,
        );
      }
    });
  }

  static const _sectionColors = [
    Color(0xFF3FB89C),
    Color(0xFFF0B36E),
    Color(0xFFB7A8F0),
    Color(0xFF6ED6BF),
  ];

  @override
  void dispose() {
    _voice.transcribing.removeListener(_onTranscribing);
    _decay?.cancel();
    _voice.cancelListening();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final router = AppRouter.instance;
    final res = _res;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StepBar(2),
        const H1('Let’s untangle what’s on your mind.'),
        const Sub(
          'Talk or type, whichever feels easier. '
          'Tagalog, English, or Taglish.',
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          minLines: 4,
          maxLines: 6,
          enabled: !_sorting && !_listening,
          style: TextStyle(
            fontSize: 15,
            color: p.ink,
          ),
          onChanged: (_) {
            if (_res != null) {
              setState(() => _res = null);
            }
          },
          decoration: kInput(
            context,
            'Everything feels like too much because…',
          ),
        ),
        const SizedBox(height: 8),
        BtnRow(
          KButton(
            _transcribing
                ? 'Cancel'
                : _listening
                    ? 'Stop talking'
                    : 'Talk instead of typing',
            _toggleTalk,
            ghost: true,
          ),
          KButton(
            _sorting ? 'Sorting...' : 'Help me sort this out',
            _sort,
          ),
        ),
        if (_transcribing) ...[
          const SizedBox(height: 8),
          const Sub('Transcribing your voice…'),
        ],
        if (_sorting) ...[
          const SizedBox(height: 16),
          const Center(
            child: CircularProgressIndicator(),
          ),
          const SizedBox(height: 8),
          const Sub(
            'Taking a moment to organize your thoughts...',
          ),
        ],
        if (res != null) ...[
          const SizedBox(height: 16),
          Text(
            'Here is what I’m noticing',
            key: _resKey,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          if (res.summary.isNotEmpty) ...[
            const SizedBox(height: 6),
            Sub(res.summary),
          ],
          for (var i = 0; i < res.sections.length; i++)
            _Way(
              color: _sectionColors[i % _sectionColors.length],
              section: res.sections[i],
            ),
          if (res.nextStep.isNotEmpty)
            KCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CardTitle('One small step'),
                  Text(
                    res.nextStep,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Sub(
            _usedFallback
                ? 'Offline mode: try again later for a fuller breakdown.'
                : 'These are suggestions to help you reflect. You decide '
                    'what fits you.',
          ),
          const SizedBox(height: 12),
          KButton('Continue to Kasama', () => router.go(KPage.kasama)),
        ],
        const SizedBox(height: 12),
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
    );
  }
}

class _Way extends StatelessWidget {
  final Color color;
  final SortSection section;

  const _Way({required this.color, required this.section});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return KCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 5, right: 10),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardTitle(section.title),
                const SizedBox(height: 4),
                if (section.kind == 'text')
                  Text(
                    section.items.join(' '),
                    style: TextStyle(fontSize: 13.5, height: 1.45, color: p.ink),
                  )
                else
                  for (final item in section.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('•  ', style: TextStyle(color: color)),
                          Expanded(
                            child: Text(
                              item,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: p.ink,
                              ),
                            ),
                          ),
                        ],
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
