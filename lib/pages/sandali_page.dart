import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../orb/orb_controller.dart';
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

  static const List<Map<String, dynamic>> _groundingSteps = [
    {
      'number': '5',
      'sense': 'things you can SEE',
      'prompt': 'Look around. Notice five things you can see.',
      'icon': Icons.visibility_rounded,
    },
    {
      'number': '4',
      'sense': 'things you can FEEL',
      'prompt': 'Notice four things you can physically feel.',
      'icon': Icons.touch_app_rounded,
    },
    {
      'number': '3',
      'sense': 'things you can HEAR',
      'prompt': 'Listen carefully for three different sounds.',
      'icon': Icons.hearing_rounded,
    },
    {
      'number': '2',
      'sense': 'things you can SMELL',
      'prompt': 'Notice two things you can smell.',
      'icon': Icons.air_rounded,
    },
    {
      'number': '1',
      'sense': 'thing you can TASTE',
      'prompt': 'Notice one thing you can taste.',
      'icon': Icons.restaurant_rounded,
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

  String _phaseFor(double elapsed) {
    return elapsed % 8 < 4 ? 'Breathe in' : 'Breathe out';
  }

  String _instructionFor(String phase) {
    return phase == 'Breathe in'
        ? 'Slowly breathe in as the flower expands.'
        : 'Slowly breathe out as the flower shrinks.';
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

    OrbController.instance.startBreathing();

    _timer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _tick(),
    );
  }

  void _resumeSession() {
    if (_remaining <= 0) {
      _startSession();
      return;
    }

    setState(() => _running = true);

    OrbController.instance.startBreathing(
      elapsed: _elapsed.toDouble(),
    );

    _timer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _tick(),
    );
  }

  void _pauseSession() {
    _timer?.cancel();
    OrbController.instance.pauseBreathing();

    setState(() => _running = false);
  }

  void _tick() {
    if (!mounted) return;

    final elapsed = OrbController.instance.breathingElapsed.floor();
    final remaining = (_sessionDuration - elapsed).clamp(0, _sessionDuration);

    if (remaining <= 0) {
      _timer?.cancel();
      OrbController.instance.resetBreathing();

      setState(() {
        _remaining = 0;
        _running = false;
        _completed = true;
        _elapsed = _sessionDuration;
      });

      return;
    }

    if (elapsed != _elapsed || remaining != _remaining) {
      setState(() {
        _elapsed = elapsed;
        _remaining = remaining;
      });
    }
  }

  void _finishSession() {
    _timer?.cancel();
    OrbController.instance.resetBreathing();

    setState(() {
      _running = false;
      _completed = false;
      _remaining = _sessionDuration;
      _elapsed = 0;
    });
  }

  Widget _sessionControls() {
    if (!_running && !_completed && _remaining == _sessionDuration) {
      return SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton.icon(
          onPressed: _startSession,
          icon: const Icon(Icons.play_arrow_rounded, size: 19),
          label: const Text('Start breathing'),
        ),
      );
    }

    if (_running) {
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 42,
              child: OutlinedButton.icon(
                onPressed: _pauseSession,
                icon: const Icon(Icons.pause_rounded, size: 18),
                label: const Text('Pause'),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 42,
              child: ElevatedButton.icon(
                onPressed: _finishSession,
                icon: const Icon(Icons.stop_rounded, size: 18),
                label: const Text('Finish'),
              ),
            ),
          ),
        ],
      );
    }

    if (!_completed && _remaining < _sessionDuration) {
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 42,
              child: ElevatedButton.icon(
                onPressed: _resumeSession,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Resume'),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 42,
              child: OutlinedButton(
                onPressed: _finishSession,
                child: const Text('End session'),
              ),
            ),
          ),
        ],
      );
    }

    if (_completed) {
      return SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton.icon(
          onPressed: _startSession,
          icon: const Icon(Icons.replay_rounded, size: 19),
          label: const Text('Start again'),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  @override
  void dispose() {
    _timer?.cancel();
    OrbController.instance.resetBreathing();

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
        const SizedBox(height: 6),
        KCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _completed ? 'Well done!' : 'Take a moment for yourself',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 3),
                if (_running)
                  ListenableBuilder(
                    listenable: OrbController.instance,
                    builder: (context, child) {
                      final phase = _phaseFor(
                        OrbController.instance.breathingElapsed,
                      );

                      return Column(
                        children: [
                          Text(
                            _instructionFor(phase),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: p.mu,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            phase,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: p.pr,
                            ),
                          ),
                        ],
                      );
                    },
                  )
                else
                  Text(
                    _completed
                        ? 'Your breathing session is complete.'
                        : 'Begin whenever you feel ready. Follow the flower.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: p.mu,
                      height: 1.2,
                    ),
                  ),
                const SizedBox(height: 3),
                Text(
                  _formatTime(_remaining),
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                    fontFeatures: const [
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: p.ln,
                    color: p.pr,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Two-minute breathing session',
                  style: TextStyle(
                    fontSize: 10,
                    color: p.mu,
                  ),
                ),
                const SizedBox(height: 9),
                _sessionControls(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const CardTitle('5-4-3-2-1 Grounding'),
        const Sub(
          'Bring your attention gently back to the present moment.',
        ),
        const SizedBox(height: 10),
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    currentGrounding['icon'] as IconData,
                    size: 30,
                    color: p.pr,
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
                          currentGrounding['prompt'] as String,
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
        const SizedBox(height: 16),
        const Note(
          'You can pause, skip an exercise, or leave anytime. '
          'Breathe comfortably at your own pace.',
        ),
        const SizedBox(height: 10),
        BtnRow(
          KButton(
            'Back',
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
