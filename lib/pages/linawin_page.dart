import 'dart:async';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../orb/orb_controller.dart';
import '../orb/orb_modes.dart';
import '../services/safety.dart';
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
  final _speech = stt.SpeechToText();
  final _resKey = GlobalKey();

  Timer? _decay;

  bool _listening = false;
  bool _sorting = false;

  String _speechBase = '';

  Sorted? _res;

  @override
  void initState() {
    super.initState();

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

  Future<void> _toggleTalk() async {
    if (_sorting) return;

    if (_listening) {
      await _speech.stop();
      _endTalk();
      return;
    }

    final ok = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          _endTalk();
        }
      },
      onError: (_) => _endTalk(),
    );

    if (!mounted) return;

    if (!ok) {
      showToast(
        context,
        'Voice input is not available. You can type instead.',
      );
      return;
    }

    String? localeId;

    try {
      final locales = await _speech.locales();

      for (final locale in locales) {
        if (locale.localeId.startsWith('fil') ||
            locale.localeId.startsWith('tl')) {
          localeId = locale.localeId;
          break;
        }
      }
    } catch (_) {}

    _speechBase = _text.text.trim();

    setState(() {
      _listening = true;
      _res = null;
    });

    _orb.setMode(OrbMode.listen);

    await _speech.listen(
      localeId: localeId,
      onResult: (result) {
        if (!mounted) return;

        final words = result.recognizedWords.trim();

        setState(() {
          _text.text = _speechBase.isEmpty
              ? words
              : words.isEmpty
                  ? _speechBase
                  : '$_speechBase $words';

          _text.selection = TextSelection.collapsed(
            offset: _text.text.length,
          );
        });

        _orb.amp = 0.8;
      },
    );
  }

  void _endTalk() {
    if (!mounted || !_listening) return;

    setState(() {
      _listening = false;
    });

    _orb.setMode(OrbMode.clear);
  }

  Future<void> _sort() async {
    if (_sorting) return;

    final text = _text.text.trim();

    if (text.isEmpty) {
      showToast(
        context,
        'Please share what is on your mind first.',
      );
      return;
    }

    await _speech.stop();

    if (!mounted) return;

    setState(() {
      _listening = false;
      _sorting = true;
      _res = null;
    });

    if (SafetyCheck.isHighRisk(text)) {
      AppRouter.instance.go(KPage.safety);
      return;
    }

    _orb.setMode(OrbMode.think);

    final result = sortIt(text);

    await Future<void>.delayed(
      const Duration(milliseconds: 1200),
    );

    if (!mounted) return;

    _orb.setMode(OrbMode.clear);

    setState(() {
      _res = result;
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

  String get _actTitle {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Kaya kong gawin ngayon';
      case ResponseLanguage.taglish:
        return 'Kaya kong gawin ngayon · Act';
      default:
        return 'What I can do now · Act';
    }
  }

  String get _laterTitle {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Puwedeng gawin mamaya';
      case ResponseLanguage.taglish:
        return 'Puwedeng mamaya · Park it';
      default:
        return 'What can wait · Park it';
    }
  }

  String get _controlTitle {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Mga bagay na hindi ko kontrolado';
      case ResponseLanguage.taglish:
        return 'Hindi ko hawak · Let it be';
      default:
        return 'What I cannot control · Let it be';
    }
  }

  String get _actEmpty {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Wala pang malinaw na aksyon na natukoy.';
      case ResponseLanguage.taglish:
        return 'Wala pang clear na action na natukoy.';
      default:
        return 'No clear action identified yet.';
    }
  }

  String get _laterEmpty {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Walang malinaw na bagay na kailangang ipagpaliban.';
      case ResponseLanguage.taglish:
        return 'Walang clear na bagay na puwedeng i-postpone.';
      default:
        return 'Nothing clearly identified to postpone.';
    }
  }

  String get _controlEmpty {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Walang malinaw na bagay sa labas ng iyong kontrol.';
      case ResponseLanguage.taglish:
        return 'Walang clear na bagay na outside your control.';
      default:
        return 'No clear outside factor identified.';
    }
  }

  String _actSuggestion(Sorted result) {
    if (result.act.isEmpty) {
      switch (result.language) {
        case ResponseLanguage.tagalog:
          return 'Pag-isipan ang isang maliit na hakbang na maaari mong simulan.';
        case ResponseLanguage.taglish:
          return 'Think of one small step na puwede mong simulan.';
        default:
          return 'Think of one small action you can start with.';
      }
    }

    final item = result.act.first;

    switch (result.language) {
      case ResponseLanguage.tagalog:
        return 'Nabanggit mo ang "$item". '
            'Subukan itong simulan sa isang maliit na hakbang.';
      case ResponseLanguage.taglish:
        return 'You mentioned "$item". '
            'Try mo itong simulan one small step at a time.';
      default:
        return 'You mentioned "$item". '
            'Try starting with one small step at a time.';
    }
  }

  String _laterSuggestion(Sorted result) {
    if (result.later.isEmpty) {
      switch (result.language) {
        case ResponseLanguage.tagalog:
          return 'Kung hindi pa ito kailangang asikasuhin, '
              'maaari mo muna itong balikan sa ibang oras.';
        case ResponseLanguage.taglish:
          return 'If hindi pa ito urgent, '
              'puwede mo muna itong balikan later.';
        default:
          return 'If it is not urgent, you can give yourself '
              'permission to return to it later.';
      }
    }

    final item = result.later.first;

    switch (result.language) {
      case ResponseLanguage.tagalog:
        return 'Maaari mong ipagpaliban ang "$item" '
            'at magtakda ng oras kung kailan mo ito babalikan.';
      case ResponseLanguage.taglish:
        return 'You can set aside "$item" '
            'and balikan ito at a time that works for you.';
      default:
        return 'You can set aside "$item" '
            'and choose a specific time to revisit it.';
    }
  }

  String _controlSuggestion(Sorted result) {
    if (result.control.isEmpty) {
      switch (result.language) {
        case ResponseLanguage.tagalog:
          return 'Ituon ang pansin sa mga bagay na kaya mong impluwensyahan. '
              'Hindi mo kailangang solusyunan ang lahat ngayon.';
        case ResponseLanguage.taglish:
          return 'Focus on things na kaya mong kontrolin. '
              'You do not have to solve everything today.';
        default:
          return 'Focus on what you can influence. '
              'You do not have to solve everything today.';
      }
    }

    final item = result.control.first;

    switch (result.language) {
      case ResponseLanguage.tagalog:
        return 'Nabanggit mo ang "$item". '
            'Tandaan na may mga bagay na hindi natin kontrolado, '
            'at ayos lang iyon.';
      case ResponseLanguage.taglish:
        return 'You mentioned "$item". '
            'May mga bagay na outside our control, and that is okay.';
      default:
        return 'You mentioned "$item". '
            'Some outcomes are outside your control, and that is okay.';
    }
  }

  String get _intro {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Narito ang maaari nating ayusin';
      case ResponseLanguage.taglish:
        return 'Here is what we can sort out';
      default:
        return 'Here is what we can sort out';
    }
  }

  String get _description {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Batay sa ibinahagi mo, narito ang ilang paraan '
            'upang maisaayos ang iyong mga iniisip.';
      case ResponseLanguage.taglish:
        return 'Based sa shinare mo, here are some ways '
            'to organize your thoughts.';
      default:
        return 'Based on what you shared, here are some ways '
            'to organize your concerns.';
    }
  }

  String get _reflectionNote {
    switch (_res?.language) {
      case ResponseLanguage.tagalog:
        return 'Mga mungkahi lamang ito upang matulungan kang magmuni-muni. '
            'Ikaw pa rin ang makakapagpasya kung ano ang angkop sa iyo.';
      case ResponseLanguage.taglish:
        return 'These are suggestions para matulungan kang mag-reflect. '
            'Ikaw pa rin ang magde-decide kung ano ang best para sa iyo.';
      default:
        return 'These suggestions are meant to help you reflect. '
            'You can decide which ones make sense for your situation.';
    }
  }

  @override
  void dispose() {
    _decay?.cancel();
    _speech.cancel();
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
            _listening ? 'Stop talking' : 'Talk instead of typing',
            _toggleTalk,
            ghost: true,
          ),
          KButton(
            _sorting ? 'Sorting...' : 'Help me sort this out',
            _sort,
          ),
        ),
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
            _intro,
            key: _resKey,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 6),
          Sub(_description),
          _Way(
            color: const Color(0xFF3FB89C),
            title: _actTitle,
            items: res.act,
            empty: _actEmpty,
            suggestion: _actSuggestion(res),
          ),
          _Way(
            color: const Color(0xFFF0B36E),
            title: _laterTitle,
            items: res.later,
            empty: _laterEmpty,
            suggestion: _laterSuggestion(res),
          ),
          _Way(
            color: const Color(0xFFB7A8F0),
            title: _controlTitle,
            items: res.control,
            empty: _controlEmpty,
            suggestion: _controlSuggestion(res),
          ),
          const SizedBox(height: 8),
          Sub(_reflectionNote),
          const SizedBox(height: 12),
          KButton(
            'Continue to Kasama',
            () => router.go(KPage.kasama),
          ),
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
  final String title;
  final List<String> items;
  final String empty;
  final String suggestion;

  const _Way({
    required this.color,
    required this.title,
    required this.items,
    required this.empty,
    required this.suggestion,
  });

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
            margin: const EdgeInsets.only(
              top: 5,
              right: 10,
            ),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardTitle(title),
                Sub(
                  items.isEmpty ? empty : items.join(' · '),
                  size: 13,
                ),
                const SizedBox(height: 6),
                Text(
                  suggestion,
                  style: TextStyle(
                    fontSize: 13,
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
