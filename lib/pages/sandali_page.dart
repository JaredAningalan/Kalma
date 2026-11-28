import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../orb/orb_controller.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

const double _kRadius = 24;
const double _kSurfaceAlpha = 0.92;

class SandaliPage extends StatefulWidget {
  const SandaliPage({super.key});

  @override
  State<SandaliPage> createState() => _SandaliPageState();
}

class _SandaliPageState extends State<SandaliPage> {
  static const int _sessionDuration = 120;
  static const int _phaseSeconds = 4;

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

  bool get _idle => !_running && !_completed && _remaining == _sessionDuration;

  bool get _paused => !_running && !_completed && _remaining < _sessionDuration;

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

  String _spokenTime(int seconds) {
    return '${seconds ~/ 60} minutes ${seconds % 60} seconds remaining';
  }

  // ───────────────────────────── Session logic ─────────────────────────────

  void _startSession() {
    _timer?.cancel();
    HapticFeedback.lightImpact();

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

  @override
  void dispose() {
    _timer?.cancel();
    OrbController.instance.resetBreathing();

    for (final controller in _groundingControllers) {
      controller.dispose();
    }

    super.dispose();
  }

  // ─────────────────────────────── Build ───────────────────────────────

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final r = AppRouter.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StepBar(1),
        const H1('Let’s slow things down.'),
        const Sub(
          'Follow a gentle rhythm. No need to force a deep breath.',
        ),
        const SizedBox(height: 16),
        _buildBreathingCard(p),
        const SizedBox(height: 32),
        const CardTitle('5-4-3-2-1 Grounding'),
        const Sub(
          'Bring your attention gently back to the present moment.',
        ),
        const SizedBox(height: 12),
        _buildGroundingCard(p),
        const SizedBox(height: 24),
        const Note(
          'You can pause, skip an exercise, or leave anytime. '
          'Breathe comfortably at your own pace.',
        ),
        const SizedBox(height: 12),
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

  // ─────────────────────────── Breathing card ───────────────────────────

  Widget _buildBreathingCard(KPalette p) {
    final progress = (_elapsed / _sessionDuration).clamp(0.0, 1.0);

    return _Panel(
      tinted: _completed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Two-minute breathing',
                  style: TextStyle(
                    color: p.mu,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Semantics(
                label: _spokenTime(_remaining),
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _completed ? p.sf : p.soft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _formatTime(_remaining),
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 112),
            child: Center(child: _buildBreathingStatus(p)),
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: p.ln,
              color: p.pr,
            ),
          ),
          const SizedBox(height: 16),
          _sessionControls(),
        ],
      ),
    );
  }

  Widget _buildBreathingStatus(KPalette p) {
    TextStyle title(Color c) => TextStyle(
          color: c,
          fontSize: 28,
          height: 1.15,
          fontWeight: FontWeight.w800,
        );

    final body = TextStyle(color: p.mu, fontSize: 14, height: 1.4);

    if (_running) {
      return ListenableBuilder(
        listenable: OrbController.instance,
        builder: (context, child) {
          final elapsed = OrbController.instance.breathingElapsed;
          final phase = _phaseFor(elapsed);
          final inPhase = elapsed % _phaseSeconds;
          final filled = (inPhase.floor() + 1).clamp(1, _phaseSeconds);

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                liveRegion: true,
                label: phase,
                child: ExcludeSemantics(
                  child: Text(phase,
                      textAlign: TextAlign.center, style: title(p.pr)),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _instructionFor(phase),
                textAlign: TextAlign.center,
                style: body,
              ),
              const SizedBox(height: 16),
              ExcludeSemantics(
                child: _PhaseDots(filled: filled, total: _phaseSeconds),
              ),
            ],
          );
        },
      );
    }

    if (_completed) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_rounded, color: p.pr, size: 40),
          const SizedBox(height: 8),
          Text('Well done!', style: title(p.ink)),
          const SizedBox(height: 8),
          Text(
            'Your breathing session is complete.',
            textAlign: TextAlign.center,
            style: body,
          ),
        ],
      );
    }

    if (_paused) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Paused', style: title(p.ink)),
          const SizedBox(height: 8),
          Text(
            'Resume whenever you feel ready.',
            textAlign: TextAlign.center,
            style: body,
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Ready when you are',
            textAlign: TextAlign.center, style: title(p.ink)),
        const SizedBox(height: 8),
        Text(
          'Begin whenever you feel ready. Follow the flower.',
          textAlign: TextAlign.center,
          style: body,
        ),
      ],
    );
  }

  Widget _sessionControls() {
    final filled = ElevatedButton.styleFrom(minimumSize: const Size(0, 52));
    final outlined = OutlinedButton.styleFrom(minimumSize: const Size(0, 52));

    if (_idle) {
      return ElevatedButton.icon(
        style: filled,
        onPressed: _startSession,
        icon: const Icon(Icons.play_arrow_rounded, size: 22),
        label: const Text('Start breathing'),
      );
    }

    if (_running) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              style: outlined,
              onPressed: _pauseSession,
              icon: const Icon(Icons.pause_rounded, size: 20),
              label: const Text('Pause'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              style: filled,
              onPressed: _finishSession,
              icon: const Icon(Icons.stop_rounded, size: 20),
              label: const Text('Finish'),
            ),
          ),
        ],
      );
    }

    if (_paused) {
      return Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              style: filled,
              onPressed: _resumeSession,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text('Resume'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              style: outlined,
              onPressed: _finishSession,
              child: const Text('End session'),
            ),
          ),
        ],
      );
    }

    // Completed.
    return ElevatedButton.icon(
      style: filled,
      onPressed: _startSession,
      icon: const Icon(Icons.replay_rounded, size: 22),
      label: const Text('Start again'),
    );
  }

  // ─────────────────────────── Grounding card ───────────────────────────

  Widget _buildGroundingCard(KPalette p) {
    final step = _groundingSteps[_groundingStep];
    final isLast = _groundingStep == _groundingSteps.length - 1;

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepChips(p),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Column(
              key: ValueKey(_groundingStep),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.soft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        step['number'] as String,
                        style: TextStyle(
                          color: p.pr,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                step['icon'] as IconData,
                                size: 20,
                                color: p.pr,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  step['sense'] as String,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 16,
                                    height: 1.25,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            step['prompt'] as String,
                            style: TextStyle(
                              color: p.mu,
                              fontSize: 13,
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
                  controller: _groundingControllers[_groundingStep],
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(color: p.ink, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Write what you notice (optional)',
                    hintStyle: TextStyle(color: p.mu, fontSize: 14),
                    contentPadding: const EdgeInsets.all(16),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.ln),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.pr, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: _groundingStep == 0
                      ? null
                      : () => setState(() => _groundingStep--),
                  child: const Text('Previous'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: () {
                    setState(() {
                      if (_groundingStep < _groundingSteps.length - 1) {
                        _groundingStep++;
                      } else {
                        _groundingStep = 0;
                      }
                    });
                  },
                  child: Text(isLast ? 'Start again' : 'Next'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 5 → 1 chips: done = check, current = filled, upcoming = outlined.
  /// Tap any chip to jump to that step.
  Widget _buildStepChips(KPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(_groundingSteps.length, (i) {
        final done = i < _groundingStep;
        final current = i == _groundingStep;
        final number = _groundingSteps[i]['number'] as String;

        final bg = current ? p.pr : (done ? p.soft : Colors.transparent);
        final fg = current ? p.pi : (done ? p.pr : p.mu);

        return MergeSemantics(
          child: Semantics(
            button: true,
            selected: current,
            label:
                'Step ${i + 1} of ${_groundingSteps.length}, ${_groundingSteps[i]['sense']}',
            child: Material(
              color: bg,
              shape: CircleBorder(
                side: BorderSide(
                  color: current ? p.pr : (done ? p.soft : p.ln),
                  width: 1.5,
                ),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _groundingStep = i),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: done
                        ? Icon(Icons.check_rounded, color: fg, size: 20)
                        : Text(
                            number,
                            style: TextStyle(
                              color: fg,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

// ═══════════════════════════ Reusable pieces ═══════════════════════════

/// Rounded surface used by both exercise cards.
class _Panel extends StatelessWidget {
  final Widget child;
  final bool tinted;

  const _Panel({required this.child, this.tinted = false});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Material(
      color: tinted ? p.soft : p.sf.withValues(alpha: _kSurfaceAlpha),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_kRadius),
        side: BorderSide(
          color: tinted ? p.pr.withValues(alpha: 0.35) : p.ln,
        ),
      ),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    );
  }
}

/// Four dots that fill once per second within each 4-second breath phase.
class _PhaseDots extends StatelessWidget {
  final int filled;
  final int total;

  const _PhaseDots({required this.filled, required this.total});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(total, (i) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 5),
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < filled ? p.pr : p.ln,
          ),
        );
      }),
    );
  }
}
