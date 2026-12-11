import 'package:flutter/material.dart';

import '../orb/orb_controller.dart';
import '../orb/orb_view.dart';

int _b(double v) => v.round().clamp(0, 255).toInt();

class OrbStage extends StatelessWidget {
  final double size;
  const OrbStage({super.key, this.size = 240});

  @override
  Widget build(BuildContext context) {
    final c = OrbController.instance;
    return ListenableBuilder(
      listenable: c,
      child: Center(child: OrbView(size: size)),
      builder: (context, child) {
        final r = _b(c.rgb[0]), g = _b(c.rgb[1]), b = _b(c.rgb[2]);
        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 0.62,
              colors: [
                Color.fromRGBO(r, g, b, c.glowOpacity),
                Color.fromRGBO(r, g, b, 0),
              ],
            ),
          ),
          child: child,
        );
      },
    );
  }
}
