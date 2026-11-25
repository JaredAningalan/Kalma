import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

class SandaliPage extends StatefulWidget {
  const SandaliPage({super.key});

  @override
  State<SandaliPage> createState() => _SandaliPageState();
}

class _SandaliPageState extends State<SandaliPage> {
  static const int _sessionDuration = 120;

  static const List<Map<String, String>> _groundingSteps = [
    {
      'number': '5',
      'sense': 'things you can SEE',
      'prompt': 'Look around. Notice five things you can see.',
      'icon': '👀',
    },
    {
      'number': '4',
      'sense': 'things you can FEEL',
      'prompt': 'Notice four things you can physically feel.',
      'icon': '🤲',
    },
    {
      'number': '3',
      'sense': 'things you can HEAR',
      'prompt': 'Listen carefully for three different sounds.',
      'icon': '👂',
    },
    {
      'number': '2',
      'sense': 'things you can SMELL',
      'prompt': 'Notice two things you can smell.',
      'icon': '🌿',
    },
    {
      'number': '1',
      'sense': 'thing you can TASTE',
      'prompt': 'Notice one thing you can taste.',
      'icon': '🍃',
    },
  ];

  Timer? _timer;

  bool _running = false;
  bool _completed = false;

  int _remaining = _sessionDuration;
  int _elapsed = 0;
  int _groundingStep = 0;

  final List<TextEditingController> _groundingControllers =
      List.generate(5, (_) => TextEditingController());

  String get _breathingPhase {
    final cycle = _elapsed % 14;

    if (cycle < 4) return 'Breathe in';
    if (cycle < 6) return 'Hold gently';
    if (cycle < 12) return 'Breathe out';
    return 'Rest';
  }

  String get _breathingInstruction {
    switch (_breathingPhase) {
      case 'Breathe in':
        return 'Let the shape open slowly.';
      case 'Hold gently':
        return 'Pause comfortably. No need to force it.';
      case 'Breathe out':
        return 'Let your breath leave gently.';
      default:
        return 'Rest before the next breath.';
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }

  void _startSession() {
    _timer?.cancel();

    setState(() {
      _running = true;
      _completed = false;
      _remaining = _sessionDuration;
      _elapsed = 0;
    });

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tick(),
    );
  }

  void _resumeSession() {
    if (_remaining <= 0) {
      _startSession();
      return;
    }

    setState(() => _running = true);

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tick(),
    );
  }

  void _pauseSession() {
    _timer?.cancel();

    setState(() => _running = false);
  }

  void _tick() {
    if (!mounted) return;

    if (_remaining <= 1) {
      _timer?.cancel();

      setState(() {
        _remaining = 0;
        _running = false;
        _completed = true;
        _elapsed = _sessionDuration;
      });

      return;
    }

    setState(() {
      _remaining--;
      _elapsed++;
    });
  }

  void _finishSession() {
    _timer?.cancel();

    setState(() {
      _running = false;
      _completed = false;
      _remaining = _sessionDuration;
      _elapsed = 0;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();

    for (final controller in _groundingControllers) {
      controller.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final r = AppRouter.instance;

    final progress = _elapsed / _sessionDuration;
    final currentGrounding = _groundingSteps[_groundingStep];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StepBar(1),
        const H1('Let’s slow things down.'),
        const Sub(
          'Follow a gentle rhythm. No need to force a deep breath.',
        ),
        const SizedBox(height: 18),
        const CardTitle('Guided Breathing'),
        const SizedBox(height: 10),
        KCard(
          child: Column(
            children: [
              Text(
                _completed
                    ? 'Well done!'
                    : _running
                        ? _breathingPhase
                        : 'Take a moment for yourself',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _completed
                    ? 'Your breathing session is complete.'
                    : _running
                        ? _breathingInstruction
                        : 'Begin whenever you feel ready.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: p.mu,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              AnimatedContainer(
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeInOut,
                width: _running && _breathingPhase == 'Breathe in'
                    ? 125
                    : _running && _breathingPhase == 'Breathe out'
                        ? 85
                        : 105,
                height: _running && _breathingPhase == 'Breathe in'
                    ? 125
                    : _running && _breathingPhase == 'Breathe out'
                        ? 85
                        : 105,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.soft,
                  border: Border.all(
                    color: p.pr.withValues(alpha: 0.35),
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.spa_rounded,
                  size: 42,
                  color: p.pr,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                _formatTime(_remaining),
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                  fontFeatures: const [
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: p.ln,
                  color: p.pr,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Two-minute breathing session',
                style: TextStyle(
                  fontSize: 12,
                  color: p.mu,
                ),
              ),
              const SizedBox(height: 18),
              if (!_running && !_completed)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _startSession,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start breathing'),
                  ),
                ),
              if (_running)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pauseSession,
                        icon: const Icon(Icons.pause_rounded),
                        label: const Text('Pause'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _finishSession,
                        icon: const Icon(Icons.stop_rounded),
                        label: const Text('Finish'),
                      ),
                    ),
                  ],
                ),
              if (!_running && _remaining < _sessionDuration)
                Row(
                  children: [
                    if (!_completed)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _resumeSession,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Resume'),
                        ),
                      ),
                    if (!_completed) const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _finishSession,
                        child: Text(
                          _completed ? 'Start again' : 'End session',
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const CardTitle('5-4-3-2-1 Grounding'),
        const Sub(
          'Bring your attention gently back to the present moment.',
        ),
        const SizedBox(height: 12),
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    currentGrounding['icon']!,
                    style: const TextStyle(fontSize: 30),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${currentGrounding['number']} '
                          '${currentGrounding['sense']}',
                          style: TextStyle(
                            color: p.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          currentGrounding['prompt']!,
                          style: TextStyle(
                            color: p.mu,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                key: ValueKey(_groundingStep),
                controller: _groundingControllers[_groundingStep],
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Write what you notice (optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _groundingStep == 0
                          ? null
                          : () {
                              setState(() => _groundingStep--);
                            },
                      child: const Text('Previous'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          if (_groundingStep < 4) {
                            _groundingStep++;
                          } else {
                            _groundingStep = 0;
                          }
                        });
                      },
                      child: Text(
                        _groundingStep == 4 ? 'Start again' : 'Next',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (index) => Container(
                    width: 24,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: index <= _groundingStep ? p.pr : p.ln,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Note(
          'You can pause, skip an exercise, or leave anytime. '
          'Breathe comfortably at your own pace.',
        ),
        const SizedBox(height: 14),
        BtnRow(
          KButton(
            'Pause',
            () => r.go(KPage.home),
            ghost: true,
          ),
          KButton(
            'Continue',
            () => r.go(KPage.linawin),
          ),
        ),
        KLink(
          'Switch to silent mode',
          () => r.go(KPage.silentMode),
        ),
      ],
    );
  }
}
