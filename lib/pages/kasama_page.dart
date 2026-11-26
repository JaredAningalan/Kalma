import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/wellness_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

class KasamaPage extends StatefulWidget {
  const KasamaPage({super.key});

  @override
  State<KasamaPage> createState() => _KasamaPageState();
}

class _KasamaPageState extends State<KasamaPage> {
  String? selectedContactId;
  bool isPreparingSignal = false;

  final WellnessService service = WellnessService.instance;

  Future<void> _showContactDialog({
    String? contactId,
    Map<String, dynamic>? contact,
  }) async {
    final nameController =
        TextEditingController(text: contact?['name'] ?? '');
    final phoneController =
        TextEditingController(text: contact?['phone'] ?? '');
    final relationshipController =
        TextEditingController(text: contact?['relationship'] ?? '');

    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(contactId == null
            ? 'Add trusted person'
            : 'Edit trusted person'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: kInput(context, 'Full name'),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Please enter a name.'
                          : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: kInput(context, 'Phone number'),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Please enter a phone number.'
                          : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: relationshipController,
                  decoration: kInput(context, 'Relationship (optional)'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              try {
                if (contactId == null) {
                  await service.addTrustedContact(
                    name: nameController.text,
                    phone: phoneController.text,
                    relationship: relationshipController.text,
                  );
                } else {
                  await service.updateTrustedContact(
                    contactId: contactId,
                    name: nameController.text,
                    phone: phoneController.text,
                    relationship: relationshipController.text,
                  );
                }

                if (!mounted) return;
                Navigator.pop(dialogContext);
                showToast(
                  context,
                  contactId == null
                      ? 'Trusted person added.'
                      : 'Contact updated.',
                );
              } catch (e) {
                if (!mounted) return;
                showToast(context, 'Unable to save contact: $e');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteContact(String contactId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove trusted person?'),
        content: const Text(
          'This person will be removed from your trusted contacts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await service.deleteTrustedContact(contactId);

      if (!mounted) return;

      setState(() {
        if (selectedContactId == contactId) {
          selectedContactId = null;
        }
      });

      showToast(context, 'Trusted person removed.');
    } catch (e) {
      if (!mounted) return;
      showToast(context, 'Unable to remove contact: $e');
    }
  }

  Future<void> _prepareSignal(
    String name,
    String phone,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Prepare support message?'),
        content: Text(
          'This message is intended for $name ($phone):\n\n'
          'Hi, I’m having a rough moment. Can you stay with me or talk for a bit?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Prepare message'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    showToast(
      context,
      'Message prepared. It has not been sent.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final router = AppRouter.instance;
    final palette = KPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StepBar(3),
        const H1('You don’t have to carry it alone.'),
        const Sub(
          'Reach out to someone you trust. You decide what to share.',
        ),

        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle('Your trusted people'),
              const Sub(
                'Add someone you feel comfortable reaching out to.',
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showContactDialog(),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add trusted person'),
                ),
              ),
              const SizedBox(height: 12),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: service.trustedContacts(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Sub(
                      'Unable to load contacts. Please try again.',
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
                    return const Sub(
                      'You haven’t added a trusted person yet.',
                    );
                  }

                  return Column(
                    children: contacts.map((doc) {
                      final contact = doc.data();
                      final isSelected =
                          selectedContactId == doc.id;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: isSelected ? palette.pr : palette.ln,
                            width: isSelected ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: RadioListTile<String>(
                          value: doc.id,
                          groupValue: selectedContactId,
                          activeColor: palette.pr,
                          onChanged: (value) {
                            setState(() {
                              selectedContactId = value;
                            });
                          },
                          title: Text(
                            contact['name'] ?? 'Unnamed contact',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            [
                              contact['relationship'] ?? '',
                              contact['phone'] ?? '',
                            ].where((value) => value.toString().isNotEmpty)
                                .join(' • '),
                          ),
                          secondary: PopupMenuButton<String>(
                            onSelected: (action) {
                              if (action == 'edit') {
                                _showContactDialog(
                                  contactId: doc.id,
                                  contact: contact,
                                );
                              } else if (action == 'delete') {
                                _deleteContact(doc.id);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Remove'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),

        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CardTitle('Send a gentle signal'),
              const Sub(
                'Choose a trusted person before preparing your message.',
              ),
              const SizedBox(height: 12),
              const Text(
                '“Hi, I’m having a rough moment. Can you stay with me or talk for a bit?”',
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 14),
              KButton(
                'I need someone with me',
                selectedContactId == null || isPreparingSignal
                    ? null
                    : () async {
                        final contacts = await service.trustedContacts().first;

                        if (!mounted) return;

                        final selected = contacts.docs
                            .where((doc) => doc.id == selectedContactId)
                            .firstOrNull;

                        if (selected == null) {
                          setState(() => selectedContactId = null);
                          showToast(context, 'Please select a contact again.');
                          return;
                        }

                        await _prepareSignal(
                          selected.data()['name'] ?? 'Trusted person',
                          selected.data()['phone'] ?? '',
                        );
                      },
              ),
              if (selectedContactId == null)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Sub(
                    'Select a trusted person to continue.',
                    size: 12,
                  ),
                ),
            ],
          ),
        ),

        const Note(
          'Your private thoughts are not shared. Preparing this message does not send it. You remain in control of what you share.',
        ),

        BtnRow(
          KButton(
            'Back',
            () => router.go(KPage.linawin),
            ghost: true,
          ),
          KButton(
            'Done',
            () => router.go(KPage.home),
            ghost: true,
          ),
        ),
      ],
    );
  }
}
