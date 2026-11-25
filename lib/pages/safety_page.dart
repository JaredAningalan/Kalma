import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/common.dart';

class SafetyPage extends StatelessWidget {
  const SafetyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final r = AppRouter.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const H1('Let’s get a person beside you.'),
        const Sub(
            'If you may be in immediate danger or might hurt yourself, contact emergency services or someone you trust now.'),
        KCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const CardTitle('Reach human support'),
            const Sub(
                'Call your local emergency number or go to the nearest emergency department. Move near someone you trust and tell them you need support.'),
            const SizedBox(height: 12),
            // TODO: add verified local hotline numbers (check the National Center for Mental Health)
            // and a call button (url_launcher, tel: link).
            KButton(
                'I want to contact someone',
                () => showToast(context,
                    'Please use your phone to contact local emergency support.')),
          ]),
        ),
        BtnRow(
          KButton('Ask my trusted person', () => r.go(KPage.kasama),
              ghost: true),
          KButton('Back to Home', () => r.go(KPage.home), ghost: true),
        ),
        const Note(
            'Kalma is not an emergency service or a substitute for professional care.'),
      ],
    );
  }
}
