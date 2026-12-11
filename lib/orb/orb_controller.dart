import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'orb_modes.dart';

class OrbRing {
  double r;
  double a;

  OrbRing(this.r, this.a);
}

class OrbController extends ChangeNotifier {
  OrbController._();

  static final OrbController instance = OrbController._();

  final ValueNotifier<OrbMode> modeN = ValueNotifier(OrbMode.idle);

  OrbMode get mode => modeN.value;

  double amp = 0;
  bool demo = false;
  double t = 0;
  double effAmp = 0;
  List<double> rgb = [63, 184, 156];
  double alpha = 1;

  double breathingScale = 1;
  double _breathingElapsed = 0;
  bool _breathingActive = false;

  double get breathingElapsed => _breathingElapsed;

  final Map<OrbMode, double> weights = {
    for (final m in OrbMode.values) m: m == OrbMode.idle ? 1.0 : 0.0,
  };

  final List<OrbRing> rings = [];

  double _ringT = 0;

  void setMode(OrbMode m) {
    if (modeN.value != m) {
      modeN.value = m;
    }
  }

  void startBreathing({double elapsed = 0}) {
    _breathingElapsed = math.max(0, elapsed);
    _breathingActive = true;
    _updateBreathingScale();
    notifyListeners();
  }

  void pauseBreathing() {
    _breathingActive = false;
    notifyListeners();
  }

  void resetBreathing() {
    _breathingActive = false;
    _breathingElapsed = 0;
    breathingScale = 1;
    notifyListeners();
  }

  void _updateBreathingScale() {
    const inhaleDuration = 4.0;
    const exhaleDuration = 4.0;
    const cycleDuration = inhaleDuration + exhaleDuration;

    final cycle = _breathingElapsed % cycleDuration;

    if (cycle < inhaleDuration) {
      final progress = cycle / inhaleDuration;
      final eased = progress * progress * (3 - 2 * progress);

      breathingScale = 0.78 + (1.18 - 0.78) * eased;
    } else {
      final progress = (cycle - inhaleDuration) / exhaleDuration;
      final eased = progress * progress * (3 - 2 * progress);

      breathingScale = 1.18 - (1.18 - 0.78) * eased;
    }
  }

  void tick(double dt, {bool reduceMotion = false}) {
    final step = dt * (reduceMotion ? 0.25 : 1);

    t += step;

    if (_breathingActive) {
      _breathingElapsed += dt;
      _updateBreathingScale();
    }

    effAmp = math.max(
      amp,
      demo && mode == OrbMode.listen
          ? 0.6 * (0.5 + 0.5 * math.sin(t * 2))
          : 0.0,
    );

    final k = math.min(1.0, dt * 2.6);

    for (final m in OrbMode.values) {
      final w = weights[m]!;
      weights[m] = w + ((m == mode ? 1.0 : 0.0) - w) * k;
    }

    final c = [0.0, 0.0, 0.0];
    var al = 0.0;

    for (final m in OrbMode.values) {
      final w = weights[m]!;

      if (w == 0) continue;

      final info = modeInfo[m]!;

      c[0] += w * info.r;
      c[1] += w * info.g;
      c[2] += w * info.b;

      al += w *
          (m == OrbMode.silent
              ? 0
              : m == OrbMode.crisis
                  ? 0.55
                  : 1);
    }

    rgb = c;
    alpha = al;

    _ringT += dt;

    if (effAmp > 0.2 && _ringT > 0.35) {
      rings.add(OrbRing(0, 0.4));
      _ringT = 0;
    }

    rings.removeWhere((g) {
      g.r += dt * 90;
      g.a -= dt * 0.45;
      return g.a <= 0;
    });

    notifyListeners();
  }

  int get glowRgb {
    int b(double v) => v.round().clamp(0, 255).toInt();

    return (b(rgb[0]) << 16) | (b(rgb[1]) << 8) | b(rgb[2]);
  }

  double get glowOpacity =>
      (0.16 * math.max(alpha, 0.3)).clamp(0.0, 1.0).toDouble();
}
