import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/wellness_service.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

Future<void> _callNumber(BuildContext context, String number) async {
  final uri = Uri(scheme: 'tel', path: number);

  try {
    final opened = await launchUrl(uri);

    if (!context.mounted) return;

    if (!opened) {
      showToast(context, 'Unable to open the phone dialer.');
    }
  } catch (e) {
    if (!context.mounted) return;
    showToast(context, 'Unable to start the call.');
  }
}

class SafetyPage extends StatelessWidget {
  const SafetyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final router = AppRouter.instance;
    final user = FirebaseAuth.instance.currentUser;
    final service = WellnessService.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const H1('You deserve support.'),
        const Sub(
          'Your safety matters. You do not have to face a difficult moment alone.',
        ),

        // IMMEDIATE SAFETY
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle('Are you in immediate danger?'),
              const Sub(
                'If you may hurt yourself or someone else, or you are '
                'in immediate danger, seek help now. Move near a trusted '
                'person and go to the nearest emergency department if needed.',
              ),
              const SizedBox(height: 14),
              KButton(
                'Call Emergency Hotline (911)',
                () => _callNumber(context, '911'),
              ),
              const SizedBox(height: 8),
              const Sub(
                'If calling is not possible, ask someone nearby to contact '
                'emergency services for you.',
                size: 12,
              ),
            ],
          ),
        ),

        // TRUSTED CONTACTS
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle('Reach someone you trust'),
              const Sub(
                'Your saved trusted people from Kasama are available here.',
              ),
              const SizedBox(height: 12),

              if (user == null)
                const Sub('Please sign in to view your trusted contacts.')
              else
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: service.trustedContacts(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Sub(
                        'Unable to load trusted contacts. Please try again.',
                      );
                    }

                    if (snapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    final contacts = snapshot.data?.docs ?? [];

                    if (contacts.isEmpty) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Sub(
                            'You have no saved trusted contacts yet.',
                          ),
                          const SizedBox(height: 8),
                          KButton(
                            'Add a trusted person',
                            () => router.go(KPage.kasama),
                            ghost: true,
                          ),
                        ],
                      );
                    }

                    return Column(
                      children: contacts.map((doc) {
                        final data = doc.data();
                        final name = data['name'] as String? ?? 'Trusted person';
                        final phone = data['phone'] as String? ?? '';
                        final relationship =
                            data['relationship'] as String? ?? '';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.black12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              if (relationship.isNotEmpty)
                                Sub(relationship),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      phone,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                  if (phone.isNotEmpty)
                                    IconButton(
                                      tooltip: 'Call $name',
                                      onPressed: () =>
                                          _callNumber(context, phone),
                                      icon: const Icon(Icons.call_outlined),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),

              const SizedBox(height: 4),
              KButton(
                'Manage trusted people',
                () => router.go(KPage.kasama),
                ghost: true,
              ),
            ],
          ),
        ),

        // PROFESSIONAL SUPPORT
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle('Professional crisis support'),
              const Sub(
                'If you need someone to talk to about emotional distress, '
                'the National Center for Mental Health provides crisis support.',
              ),
              const SizedBox(height: 12),

              const Text(
                'NCMH Crisis Hotline',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),

              _HotlineRow(
                label: '1553 — Nationwide hotline',
                number: '1553',
              ),
              _HotlineRow(
                label: '0917-899-8727 — Globe/TM',
                number: '09178998727',
              ),
              _HotlineRow(
                label: '0919-057-1553 — Smart/TNT',
                number: '09190571553',
              ),

              const Note(
                'If a number cannot be reached, try another available '
                'support option or seek in-person emergency assistance.',
              ),
            ],
          ),
        ),

        // PERSONAL SAFETY PLAN
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle('My immediate safety steps'),
              const Sub(
                'Consider these steps when things feel overwhelming:',
              ),
              const SizedBox(height: 12),
              const _SafetyStep(
                number: '1',
                text: 'Move to a place where you feel safer, preferably '
                    'near someone you trust.',
              ),
              const _SafetyStep(
                number: '2',
                text: 'Tell a trusted person what is happening and '
                    'ask them to stay with you.',
              ),
              const _SafetyStep(
                number: '3',
                text: 'Move away from situations or objects that could '
                    'put you in danger.',
              ),
              const _SafetyStep(
                number: '4',
                text: 'Contact professional support or emergency services '
                    'if you need immediate help.',
              ),
            ],
          ),
        ),

        BtnRow(
          KButton(
            'Ask my trusted person',
            () => router.go(KPage.kasama),
            ghost: true,
          ),
          KButton(
            'Back to Home',
            () => router.go(KPage.home),
            ghost: true,
          ),
        ),

        const Note(
          'KALMA is not an emergency service, crisis hotline, '
          'or substitute for professional mental health care.',
        ),
      ],
    );
  }
}

class _HotlineRow extends StatelessWidget {
  final String label;
  final String number;

  const _HotlineRow({
    required this.label,
    required this.number,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: 'Call $number',
            onPressed: () => _callNumber(context, number),
            icon: const Icon(Icons.call_outlined),
          ),
        ],
      ),
    );
  }
}

class _SafetyStep extends StatelessWidget {
  final String number;
  final String text;

  const _SafetyStep({
    required this.number,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 13,
            child: Text(
              number,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
