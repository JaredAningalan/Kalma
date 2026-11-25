import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_state.dart';
import '../widgets/common.dart';

class SilentModePage extends StatefulWidget {
  const SilentModePage({super.key});

  @override
  State<SilentModePage> createState() => _SilentModePageState();
}

class _SilentModePageState extends State<SilentModePage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => HapticFeedback.lightImpact(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = AppRouter.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const H1('It’s okay not to speak.'),
        const Sub('Stay here for a moment. The orb stays quiet with you.'),
        const KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CardTitle('Quiet support'),
              Sub(
                'No voice input or spoken replies. Use text if you want, '
                'or simply do nothing.',
              ),
            ],
          ),
        ),
        BtnRow(
          KButton(
            'I’m okay to leave',
            () => r.go(KPage.home),
            ghost: true,
          ),
          KButton(
            'Type instead',
            () => r.go(KPage.chat),
          ),
        ),
      ],
    );
  }
}
