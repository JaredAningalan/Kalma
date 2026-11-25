import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/common.dart';

class KasamaPage extends StatelessWidget {
  const KasamaPage({super.key});

  @override
  Widget build(BuildContext context) {
    final r = AppRouter.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StepBar(3),
        const H1('You don’t have to carry it alone.'),
        const Sub('Reach out to someone you trust. You decide what to share.'),
        const KCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CardTitle('Your trusted person'),
            Sub('Paired contact · demo preview'),
          ]),
        ),
        KCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const CardTitle('Send a gentle signal'),
            const Sub(
                '“Hi, I’m having a rough moment. Can you stay with me or talk for a bit?”'),
            const SizedBox(height: 12),
            // TODO: pair two phones (code) and send a push notification with Firebase Cloud Messaging.
            KButton(
                'I need someone with me',
                () => showToast(
                    context, 'Demo signal prepared. No message was sent.')),
          ]),
        ),
        const Note(
            'Your private thoughts are not shared. Only the message you choose goes to your contact.'),
        BtnRow(
          KButton('Back', () => r.go(KPage.linawin), ghost: true),
          KButton('Done', () => r.go(KPage.home), ghost: true),
        ),
      ],
    );
  }
}
