import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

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
  final Set<String> selectedContactIds = <String>{};
  bool isPreparingSignal = false;
  List<_SelectedTrustedPerson> _pendingRecipients = [];
  int _nextRecipientIndex = 0;

  final WellnessService service = WellnessService.instance;

  static const String _defaultSupportMessage =
      'Hi, I’m having a rough moment. Can you stay with me or talk for a bit?';

  String _supportMessage = _defaultSupportMessage;
  final TextEditingController _messageController = TextEditingController();

  bool get _isMessageEdited => _supportMessage != _defaultSupportMessage;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _editSupportMessage() async {
    _messageController.text = _supportMessage;

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit your message'),
        content: TextField(
          controller: _messageController,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 300,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Write a message to your trusted person...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              _messageController
                ..text = _defaultSupportMessage
                ..selection = TextSelection.collapsed(
                  offset: _defaultSupportMessage.length,
                );
            },
            child: const Text('Restore default'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save message'),
          ),
        ],
      ),
    );

    if (shouldSave == true && mounted) {
      final editedMessage = _messageController.text.trim();

      if (editedMessage.isEmpty) {
        showToast(context, 'Your message cannot be empty.');
        return;
      }

      setState(() => _supportMessage = editedMessage);
      showToast(context, 'Your message has been updated.');
    }
  }

  Future<void> _showContactDialog({
    String? contactId,
    Map<String, dynamic>? contact,
  }) async {
    final result = await showDialog<_ContactDialogResult>(
      context: context,
      builder: (_) => _TrustedContactDialog(
        initialName: contact?['name']?.toString() ?? '',
        initialPhone: contact?['phone']?.toString() ?? '',
        initialRelationship: contact?['relationship']?.toString() ?? '',
        isEditing: contactId != null,
      ),
    );

    if (result == null || !mounted) return;

    try {
      if (contactId == null) {
        await service.addTrustedContact(
          name: result.name,
          phone: result.phone,
          relationship: result.relationship,
        );
      } else {
        await service.updateTrustedContact(
          contactId: contactId,
          name: result.name,
          phone: result.phone,
          relationship: result.relationship,
        );
      }

      if (!mounted) return;

      showToast(
        context,
        contactId == null ? 'Trusted person added.' : 'Contact updated.',
      );
    } catch (e) {
      if (!mounted) return;
      showToast(context, 'Unable to save contact: $e');
    }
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
        selectedContactIds.remove(contactId);
        _pendingRecipients.removeWhere((person) => person.id == contactId);
      });

      showToast(context, 'Trusted person removed.');
    } catch (e) {
      if (!mounted) return;
      showToast(context, 'Unable to remove contact: $e');
    }
  }

  Future<void> _startSupportSms(
    List<_SelectedTrustedPerson> recipients,
  ) async {
    if (recipients.isEmpty) {
      showToast(context, 'Choose at least one trusted person first.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Send a gentle signal?'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'You will prepare a separate SMS for each person:',
              ),
              const SizedBox(height: 10),
              ...recipients.map(
                (person) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• ${person.name} (${person.phone})'),
                ),
              ),
              const SizedBox(height: 10),
              const Text('Message:'),
              const SizedBox(height: 4),
              Text(_supportMessage),
              const SizedBox(height: 10),
              const Text(
                'Your messaging app will open one recipient at a time. '
                'Review and send each message, then return to KALMA to continue.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.sms_outlined),
            label: const Text('Continue'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _pendingRecipients = List<_SelectedTrustedPerson>.from(recipients);
      _nextRecipientIndex = 0;
    });

    await _openNextRecipientSms();
  }

  Future<void> _openNextRecipientSms() async {
    if (!mounted || _nextRecipientIndex >= _pendingRecipients.length) {
      return;
    }

    final person = _pendingRecipients[_nextRecipientIndex];
    final cleanPhone = person.phone.trim();

    if (cleanPhone.isEmpty) {
      showToast(
        context,
        '${person.name} has no saved phone number. Skipped.',
      );
      setState(() => _nextRecipientIndex++);
      return;
    }

    setState(() => isPreparingSignal = true);

    try {
      final smsUri = Uri(
        scheme: 'sms',
        path: cleanPhone,
        queryParameters: <String, String>{'body': _supportMessage},
      );

      final opened = await launchUrl(
        smsUri,
        mode: LaunchMode.externalApplication,
      );

      if (!mounted) return;

      if (opened) {
        showToast(
          context,
          'SMS composer opened for ${person.name}. Send it, then return to KALMA.',
        );
      } else {
        showToast(
          context,
          'Unable to open SMS for ${person.name}. You can try again.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      showToast(context, 'Unable to open SMS: $e');
    } finally {
      if (mounted) setState(() => isPreparingSignal = false);
    }
  }

  void _continueToNextRecipient() {
    if (_nextRecipientIndex >= _pendingRecipients.length) return;

    setState(() => _nextRecipientIndex++);

    if (_nextRecipientIndex >= _pendingRecipients.length) {
      setState(() {
        _pendingRecipients = [];
        _nextRecipientIndex = 0;
      });

      showToast(
        context,
        'All selected SMS composers have been opened. Sending is not verified by KALMA.',
      );
      return;
    }

    _openNextRecipientSms();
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

                  if (snapshot.connectionState == ConnectionState.waiting) {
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
                      final isSelected = selectedContactIds.contains(doc.id);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: isSelected ? palette.pr : palette.ln,
                            width: isSelected ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: CheckboxListTile(
                            value: isSelected,
                            activeColor: palette.pr,
                            onChanged: (value) {
                              setState(() {
                                if (value == true) {
                                  selectedContactIds.add(doc.id);
                                } else {
                                  selectedContactIds.remove(doc.id);
                                }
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
                              ]
                                  .where(
                                    (value) => value.toString().isNotEmpty,
                                  )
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
              const CardTitle('Need someone you trust?'),
              const Sub(
                'Let someone you trust know that you could use a little support.',
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.sf,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.ln),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Your message',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        if (_isMessageEdited)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: palette.pr.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Edited',
                              style: TextStyle(
                                color: palette.pr,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '“$_supportMessage”',
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed:
                            isPreparingSignal ? null : _editSupportMessage,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit message'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              KButton(
                isPreparingSignal ? 'Opening SMS...' : 'Send a gentle signal',
                () async {
                  if (isPreparingSignal) return;

                  if (_pendingRecipients.isNotEmpty) {
                    _continueToNextRecipient();
                    return;
                  }

                  if (selectedContactIds.isEmpty) {
                    showToast(
                      context,
                      'Choose your trusted person first.',
                    );
                    return;
                  }

                  setState(() => isPreparingSignal = true);

                  try {
                    final contacts = await service.trustedContacts().first;

                    if (!mounted) return;

                    final selected = contacts.docs
                        .where(
                      (doc) => selectedContactIds.contains(doc.id),
                    )
                        .map((doc) {
                      final data = doc.data();

                      return _SelectedTrustedPerson(
                        id: doc.id,
                        name: data['name']?.toString() ?? 'Trusted person',
                        phone: data['phone']?.toString() ?? '',
                      );
                    }).toList();

                    if (selected.isEmpty) {
                      setState(() => selectedContactIds.clear());
                      showToast(
                        context,
                        'Please select your trusted people again.',
                      );
                      return;
                    }

                    setState(() => isPreparingSignal = false);
                    await _startSupportSms(selected);
                  } catch (e) {
                    if (!mounted) return;
                    showToast(context, 'Unable to load contacts: $e');
                  } finally {
                    if (mounted && isPreparingSignal) {
                      setState(() => isPreparingSignal = false);
                    }
                  }
                },
                ghost: selectedContactIds.isEmpty || isPreparingSignal,
              ),
              if (selectedContactIds.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Sub(
                    'Choose one or more trusted people above.',
                    size: 12,
                  ),
                ),
              if (_pendingRecipients.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.sf,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.ln),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recipient ${_nextRecipientIndex + 1} of ${_pendingRecipients.length}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'After sending or reviewing the current SMS, return here to continue with ${_nextRecipientIndex + 1 < _pendingRecipients.length ? _pendingRecipients[_nextRecipientIndex + 1].name : 'finish'}.',
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: isPreparingSignal
                              ? null
                              : _continueToNextRecipient,
                          icon: const Icon(Icons.arrow_forward),
                          label: Text(
                            _nextRecipientIndex + 1 < _pendingRecipients.length
                                ? 'Continue to next person'
                                : 'Finish',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Note(
          'KALMA opens your messaging app separately for each selected person. You review and send every SMS yourself. KALMA cannot verify whether a message was sent or delivered.',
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

class _SelectedTrustedPerson {
  const _SelectedTrustedPerson({
    required this.id,
    required this.name,
    required this.phone,
  });

  final String id;
  final String name;
  final String phone;
}

class _ContactDialogResult {
  const _ContactDialogResult({
    required this.name,
    required this.phone,
    required this.relationship,
  });

  final String name;
  final String phone;
  final String relationship;
}

class _TrustedContactDialog extends StatefulWidget {
  const _TrustedContactDialog({
    required this.initialName,
    required this.initialPhone,
    required this.initialRelationship,
    required this.isEditing,
  });

  final String initialName;
  final String initialPhone;
  final String initialRelationship;
  final bool isEditing;

  @override
  State<_TrustedContactDialog> createState() => _TrustedContactDialogState();
}

class _TrustedContactDialogState extends State<_TrustedContactDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _relationshipController;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.initialName);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _relationshipController =
        TextEditingController(text: widget.initialRelationship);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _relationshipController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop(
      _ContactDialogResult(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        relationship: _relationshipController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.isEditing ? 'Edit trusted person' : 'Add trusted person',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: kInput(context, 'Full name'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter a name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                maxLength: 11,
                decoration: kInput(context, 'Phone number').copyWith(
                  hintText: '09XXXXXXXXX',
                  counterText: '',
                ),
                validator: (value) {
                  final phone = value?.trim() ?? '';

                  if (phone.isEmpty) {
                    return 'Phone number is required.';
                  }

                  if (!RegExp(r'^09\d{9}$').hasMatch(phone)) {
                    return 'Enter an 11-digit number starting with 09.';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _relationshipController,
                decoration: kInput(context, 'Relationship (optional)'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
