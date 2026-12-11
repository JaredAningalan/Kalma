import 'dart:math' as math;

enum OrbMode {
  idle,
  listen,
  think,
  speak,
  calm,
  clear,
  connect,
  silent,
  crisis,
}

class ModeInfo {
  final String name;
  final String desc;
  final int hex;

  const ModeInfo(this.name, this.desc, this.hex);

  int get r => (hex >> 16) & 0xFF;
  int get g => (hex >> 8) & 0xFF;
  int get b => hex & 0xFF;
}

const Map<OrbMode, ModeInfo> modeInfo = {
  OrbMode.idle: ModeInfo(
    'Ready',
    'Kalma is ready when you are',
    0xFF3FB89C,
  ),
  OrbMode.listen: ModeInfo(
    'Listening',
    'Kalma is listening to your voice',
    0xFF6ED6BF,
  ),
  OrbMode.think: ModeInfo(
    'Preparing',
    'Kalma is getting ready for you',
    0xFFB7A8F0,
  ),
  OrbMode.speak: ModeInfo(
    'Responding',
    'Kalma has something to share with you',
    0xFF3FB89C,
  ),
  OrbMode.calm: ModeInfo(
    'Breathing',
    'Follow along with a calming breathing exercise',
    0xFF6ED6BF,
  ),
  OrbMode.clear: ModeInfo(
    'Reflecting',
    'Take a moment to understand your thoughts',
    0xFFF0B36E,
  ),
  OrbMode.connect: ModeInfo(
    'Connecting',
    'Explore activities that support your well-being',
    0xFFF0B36E,
  ),
  OrbMode.silent: ModeInfo(
    'Quiet Time',
    'Enjoy a quiet moment for yourself',
    0xFF9DB3A9,
  ),
  OrbMode.crisis: ModeInfo(
    'Safety Support',
    'Find support and guidance when you need it',
    0xFFB7A8F0,
  ),
};

double orbShape(OrbMode m, double a, double t, double amp) {
  switch (m) {
    case OrbMode.idle:
      return 0.95 + 0.05 * math.sin(t * 1.2);

    case OrbMode.listen:
      return 0.88 +
          amp *
              (0.1 +
                  0.32 * math.sin(3 * a + t * 4) +
                  0.22 * math.sin(5 * a - t * 5));

    case OrbMode.think:
      return 1 + 0.1 * math.sin(5 * a - 3 * t) + 0.05 * math.sin(3 * a + 2 * t);

    case OrbMode.speak:
      return 0.95 + 0.08 * math.sin(t * 5) + 0.05 * math.sin(8 * a + t * 6);

    case OrbMode.calm:
      return (0.8 + 0.2 * math.sin(t * 0.8)) *
          (0.74 + 0.26 * math.cos(3 * a).abs()) *
          1.15;

    case OrbMode.clear:
      return (0.5 + 0.5 * math.cos(1.5 * a + t * 0.3).abs()) * 1.15;

    case OrbMode.connect:
      return (0.5 + 0.5 * math.cos(a).abs()) *
          1.2 *
          (1 + 0.03 * math.sin(t * 3));

    case OrbMode.silent:
      return 0.9 + 0.02 * math.sin(t);

    case OrbMode.crisis:
      return 0.65 + 0.015 * math.sin(t * 0.5);
  }
}
