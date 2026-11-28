import 'package:flutter/material.dart';

import '../theme/palette.dart';

class H1 extends StatelessWidget {
  final String text;
  const H1(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 26,
            height: 1.18,
            letterSpacing: -0.5,
            fontWeight: FontWeight.w700,
            color: KPalette.of(context).ink,
          ),
        ),
      );
}

class Sub extends StatelessWidget {
  final String text;
  final TextAlign align;
  final double size;
  const Sub(this.text,
      {super.key, this.align = TextAlign.start, this.size = 14});

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: align,
        style: TextStyle(
            fontSize: size, height: 1.55, color: KPalette.of(context).mu),
      );
}

class Note extends StatelessWidget {
  final String text;
  const Note(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Sub(text, align: TextAlign.center, size: 12),
      );
}

class KButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool ghost;
  const KButton(this.label, this.onTap, {super.key, this.ghost = false});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: ghost ? BorderSide(color: p.ln) : BorderSide.none,
    );
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: Material(
        color: ghost ? p.sf : p.pr,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: ghost ? FontWeight.w600 : FontWeight.w700,
                  color: ghost ? p.ink : p.pi,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BtnRow extends StatelessWidget {
  final Widget a;
  final Widget b;
  const BtnRow(this.a, this.b, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(children: [
          Expanded(child: a),
          const SizedBox(width: 10),
          Expanded(child: b)
        ]),
      );
}

class KLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const KLink(this.label, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KPalette.of(context).mu,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      );
}

class KCard extends StatelessWidget {
  final Widget child;
  const KCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.sf,
        border: Border.all(color: p.ln),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

class CardTitle extends StatelessWidget {
  final String text;
  const CardTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: KPalette.of(context).ink)),
      );
}

class StepBar extends StatelessWidget {
  final int step;
  const StepBar(this.step, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(children: [
        for (var i = 1; i <= 3; i++) ...[
          Expanded(
            child: Container(
              height: 3,
              decoration: BoxDecoration(
                color: i <= step ? p.pr : p.ln,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          if (i < 3) const SizedBox(width: 5),
        ],
      ]),
    );
  }
}

InputDecoration kInput(BuildContext context, String hint) {
  final p = KPalette.of(context);
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: p.mu),
    filled: true,
    fillColor: p.sf,
    contentPadding: const EdgeInsets.all(13),
    border: border(p.ln),
    enabledBorder: border(p.ln),
    focusedBorder: border(p.pr, 2),
  );
}

void showToast(BuildContext context, String message) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
      content: Text(message), duration: const Duration(milliseconds: 2600)));
}
