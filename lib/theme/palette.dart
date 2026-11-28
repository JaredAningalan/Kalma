import 'package:flutter/material.dart';

class KPalette {
  final Color bg, sf, ink, mu, ln, pr, pi, soft;

  const KPalette({
    required this.bg,
    required this.sf,
    required this.ink,
    required this.mu,
    required this.ln,
    required this.pr,
    required this.pi,
    required this.soft,
  });

  static const light = KPalette(
    bg: Color(0xFFF4F7F5),
    sf: Color(0xFFFFFFFF),
    ink: Color(0xFF14231D),
    mu: Color(0xFF55665E),
    ln: Color(0xFFDFE7E2),
    pr: Color(0xFF1B5E4B),
    pi: Color(0xFFFFFFFF),
    soft: Color(0xFFE6F2ED),
  );

  static const dark = KPalette(
    bg: Color(0xFF10252F),
    sf: Color(0xFF173A46),
    ink: Color(0xFFE9F2EE),
    mu: Color(0xFFA7C2C8),
    ln: Color(0xFF2B4F5C),
    pr: Color(0xFF5FD3AE),
    pi: Color(0xFF0D1F27),
    soft: Color(0xFF1E4654),
  );

  static KPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class AppTheme {
  static ThemeData light() => _build(KPalette.light, Brightness.light);
  static ThemeData dark() => _build(KPalette.dark, Brightness.dark);

  static ThemeData _build(KPalette p, Brightness b) {
    final base = ThemeData(useMaterial3: true, brightness: b);
    return base.copyWith(
      scaffoldBackgroundColor: p.bg,
      colorScheme: base.colorScheme.copyWith(
        primary: p.pr,
        onPrimary: p.pi,
        surface: p.sf,
        onSurface: p.ink,
      ),
      textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: TextStyle(color: p.bg, fontSize: 13),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
