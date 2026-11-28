import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'orb_controller.dart';
import 'orb_modes.dart';

class OrbView extends StatefulWidget {
  final double size;

  const OrbView({super.key, this.size = 240});

  @override
  State<OrbView> createState() => _OrbViewState();
}

class _OrbViewState extends State<OrbView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _reduce = false;
  final _c = OrbController.instance;

  @override
  void initState() {
    super.initState();

    _ticker = createTicker((d) {
      final dt = ((d - _last).inMicroseconds / 1e6).clamp(0.0, 0.05).toDouble();
      _last = d;
      _c.tick(dt, reduceMotion: _reduce);
    })
      ..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.of(context).disableAnimations;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Semantics(
          label: 'A glowing orb that changes shape with each step',
          child: CustomPaint(painter: _OrbPainter(_c)),
        ),
      ),
    );
  }
}

int _b(double v) => v.round().clamp(0, 255).toInt();

Color _col(List<double> v, double o) => Color.fromRGBO(
      _b(v[0]),
      _b(v[1]),
      _b(v[2]),
      o.clamp(0.0, 1.0).toDouble(),
    );

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.c) : super(repaint: c);

  final OrbController c;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final k = s / 480;
    final b = s * 0.27;
    final cc = s / 2;
    const n = 120;
    final rgb = c.rgb;
    final al = c.alpha.clamp(0.0, 1.0).toDouble();

    for (final g in c.rings) {
      canvas.drawCircle(
        Offset(cc, cc),
        b + g.r * k,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _col(rgb, g.a),
      );
    }

    final path = Path();

    for (var i = 0; i <= n; i++) {
      final a = i / n * math.pi * 2;
      var r = 0.0;

      for (final m in OrbMode.values) {
        final w = c.weights[m]!;
        if (w > 0.002) {
          r += w * orbShape(m, a, c.t, c.effAmp);
        }
      }

      r *= b * c.breathingScale;

      final px = cc + r * math.cos(a);
      final py = cc + r * math.sin(a);

      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }

    path.close();

    if (al > 0.02) {
      canvas.drawPath(
        path,
        Paint()
          ..color = _col(rgb, 0.5 * al)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            s * 0.045,
          ),
      );

      final light = [
        for (final v in rgb) v + (255 - v) * 0.55,
      ];
      const deep = [27.0, 94.0, 75.0];
      final dark = [
        for (var i = 0; i < 3; i++) rgb[i] * 0.5 + deep[i] * 0.5,
      ];

      final shader = ui.Gradient.radial(
        Offset(cc - b * 0.28, cc - b * 0.32),
        b * 1.3,
        [
          _col(light, al),
          _col(rgb, al),
          _col(dark, al),
        ],
        [0.0, 0.5, 1.0],
      );

      canvas.drawPath(
        path,
        Paint()..shader = shader,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 + 3 * c.weights[OrbMode.silent]!
        ..color = _col(rgb, 0.9),
    );
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) => false;
}
