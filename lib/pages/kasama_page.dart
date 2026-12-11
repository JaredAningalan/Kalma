import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter/semantics.dart';
import '../services/wellness_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Design tokens (local to this page)
// ─────────────────────────────────────────────────────────────────────────────

/// Spacing rhythm: 4 / 8 / 12 / 16 / 24.
const double _s1 = 4, _s2 = 8, _s3 = 12, _s4 = 16, _s6 = 24;

/// Minimum touch target (Material 48dp).
const double _minTap = 48;

/// Readable measure on tablets / landscape.
const double _maxW = 560;

bool _reduceMotion(BuildContext c) => MediaQuery.of(c).disableAnimations;

/// Motion token: collapses to zero when the OS asks for reduced motion.
Duration _dur(BuildContext c, [int ms = 180]) =>
    _reduceMotion(c) ? Duration.zero : Duration(milliseconds: ms);

String _initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

String _firstName(String name) {
  final t = name.trim();
  if (t.isEmpty) return 'them';
  return t.split(RegExp(r'\s+')).first;
}

Future<T?> _showSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: KPalette.of(context).sf,
    builder: (_) => child,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
//
//   1. Reach out to  → tappable contact cards (avatar, check, ⋮)
//   2. Message       → one tappable quote card
//   3. One CTA       → "Send to 2"
//   Sending          → compact progress card (Stop / Next)
//   Finished         → short, calm confirmation
// ─────────────────────────────────────────────────────────────────────────────

class KasamaPage extends StatefulWidget {
  const KasamaPage({super.key});

  @override
  State<KasamaPage> createState() => _KasamaPageState();
}

class _KasamaPageState extends State<KasamaPage> {
  final Set<String> selectedContactIds = <String>{};
  bool isPreparingSignal = false;
  bool _finished = false;
  List<_SelectedTrustedPerson> _pendingRecipients = [];
  int _nextRecipientIndex = 0;

  final WellnessService service = WellnessService.instance;

  // One subscription for the page's lifetime so selecting a contact never
  // re-creates the stream (which flashed a spinner).
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _contactsStream =
      service.trustedContacts();

  static const String _defaultSupportMessage =
      'Hi, I’m having a rough moment. Can you stay with me or talk for a bit?';

  String _supportMessage = _defaultSupportMessage;

  bool get _isMessageEdited => _supportMessage != _defaultSupportMessage;
  bool get _sending => _pendingRecipients.isNotEmpty;

  // ───────────────────────────── Actions ─────────────────────────────

  Future<void> _editSupportMessage() async {
    final saved = await _showSheet<String>(
      context,
      _MessageSheet(
        initial: _supportMessage,
        defaultMessage: _defaultSupportMessage,
      ),
    );

    if (saved == null || !mounted) return;

    setState(() => _supportMessage = saved);
    showToast(context, 'Message updated.');
  }

  void _restoreDefaultMessage() {
    setState(() => _supportMessage = _defaultSupportMessage);
    showToast(context, 'Default restored.');
  }

  Future<void> _showContactSheet({
    String? contactId,
    Map<String, dynamic>? contact,
  }) async {
    final result = await _showSheet<_ContactDialogResult>(
      context,
      _TrustedContactSheet(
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

      showToast(context, contactId == null ? 'Person added.' : 'Saved.');
    } catch (e) {
      debugPrint('Kasama save contact error: $e');
      if (!mounted) return;
      showToast(context, 'Couldn’t save. Please try again.');
    }
  }

  Future<void> _deleteContact(String contactId, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final cs = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          icon: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: cs.error.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.person_remove_alt_1_rounded,
              size: 28,
              color: cs.error,
            ),
          ),
          title: Text('Remove $name?', textAlign: TextAlign.center),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowAlignment: OverflowBarAlignment.center,
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(110, 48)),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
                minimumSize: const Size(110, 48),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await service.deleteTrustedContact(contactId);

      if (!mounted) return;

      setState(() {
        selectedContactIds.remove(contactId);
        _pendingRecipients.removeWhere((person) => person.id == contactId);
      });

      showToast(context, 'Removed.');
    } catch (e) {
      debugPrint('Kasama delete contact error: $e');
      if (!mounted) return;
      showToast(context, 'Couldn’t remove. Please try again.');
    }
  }

  Future<void> _onSendPressed() async {
    if (isPreparingSignal) return;

    if (selectedContactIds.isEmpty) {
      showToast(context, 'Tap someone to choose them first.');
      return;
    }

    setState(() => isPreparingSignal = true);

    try {
      final contacts = await service.trustedContacts().first;

      if (!mounted) return;

      final selected = contacts.docs
          .where((doc) => selectedContactIds.contains(doc.id))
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
        showToast(context, 'Please choose again.');
        return;
      }

      setState(() => isPreparingSignal = false);
      await _startSupportSms(selected);
    } catch (e) {
      debugPrint('Kasama load contacts error: $e');
      if (!mounted) return;
      showToast(context, 'Couldn’t load contacts. Please try again.');
    } finally {
      if (mounted && isPreparingSignal) {
        setState(() => isPreparingSignal = false);
      }
    }
  }

  Future<void> _startSupportSms(
    List<_SelectedTrustedPerson> recipients,
  ) async {
    if (recipients.isEmpty) return;

    final confirmed = await _showSheet<bool>(
      context,
      _ReviewSheet(recipients: recipients, message: _supportMessage),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _finished = false;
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
      showToast(context, '${_firstName(person.name)} has no number. Skipped.');
      _continueToNextRecipient();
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

      if (!opened) {
        showToast(
          context,
          'Couldn’t open SMS for ${_firstName(person.name)}. Try again.',
        );
      }
    } catch (e) {
      debugPrint('Kasama SMS error: $e');
      if (!mounted) return;
      showToast(context, 'Couldn’t open your messaging app.');
    } finally {
      if (mounted) setState(() => isPreparingSignal = false);
    }
  }

  void _continueToNextRecipient() {
    if (_nextRecipientIndex >= _pendingRecipients.length) return;

    final next = _nextRecipientIndex + 1;

    if (next >= _pendingRecipients.length) {
      setState(() {
        _pendingRecipients = [];
        _nextRecipientIndex = 0;
        _finished = true;
      });
      HapticFeedback.mediumImpact();
      return;
    }

    setState(() => _nextRecipientIndex = next);
    _openNextRecipientSms();
  }

  /// Escape route: end the sending session at any point.
  void _stopSending() {
    setState(() {
      _pendingRecipients = [];
      _nextRecipientIndex = 0;
    });
  }

  void _startOver() {
    setState(() {
      _finished = false;
      selectedContactIds.clear();
    });
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final router = AppRouter.instance;
    final p = KPalette.of(context);
    final count = selectedContactIds.length;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxW),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const StepBar(3),
            const H1('You don’t have to carry it alone.'),
            if (!_finished && !_sending) const Sub('Pick who to reach out to.'),
            const SizedBox(height: _s4),
            if (_finished)
              _DoneCard(
                onDone: () => router.go(KPage.home),
                onAgain: _startOver,
              )
            else if (_sending)
              _SendProgressCard(
                recipients: _pendingRecipients,
                index: _nextRecipientIndex,
                busy: isPreparingSignal,
                onNext: _continueToNextRecipient,
                onStop: _stopSending,
                onReopen: _openNextRecipientSms,
              )
            else ...[
              // ── 1. Who ──
              _buildContacts(p),

              // ── 2. Message ──
              const SizedBox(height: _s6),
              const _SectionTitle('Message'),
              const SizedBox(height: _s2),
              _MessageCard(
                message: _supportMessage,
                edited: _isMessageEdited,
                onEdit: _editSupportMessage,
                onRestore: _restoreDefaultMessage,
              ),

              // ── 3. One clear action ──
              const SizedBox(height: _s6),
              KButton(
                isPreparingSignal
                    ? 'Opening...'
                    : count == 0
                        ? 'Choose someone to send'
                        : 'Send to $count',
                _onSendPressed,
                ghost: count == 0 || isPreparingSignal,
              ),
            ],
            if (!_finished) ...[
              const SizedBox(height: _s4),
              const Note(
                'You send each SMS yourself. KALMA can’t confirm delivery.',
              ),
            ],
            // Back / Done are hidden mid-session so progress isn't lost by
            // accident; "Stop" on the progress card is the way out.
            if (!_sending && !_finished) ...[
              const SizedBox(height: _s2),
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
          ],
        ),
      ),
    );
  }

  Widget _buildContacts(KPalette p) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _contactsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _InfoMessage(
            icon: Icons.error_outline_rounded,
            text: 'Couldn’t load contacts. Check your connection.',
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _ContactsSkeleton();
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return _EmptyContacts(onAdd: () => _showContactSheet());
        }

        final allSelected =
            docs.every((d) => selectedContactIds.contains(d.id));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(
              'Reach out to',
              trailing: docs.length > 1
                  ? _InlineAction(
                      icon: allSelected
                          ? Icons.deselect_rounded
                          : Icons.select_all_rounded,
                      label: allSelected ? 'Clear' : 'Select all',
                      onTap: () => setState(() {
                        if (allSelected) {
                          selectedContactIds.clear();
                        } else {
                          selectedContactIds.addAll(docs.map((d) => d.id));
                        }
                      }),
                    )
                  : null,
            ),
            const SizedBox(height: _s2),
            for (final doc in docs)
              Padding(
                padding: const EdgeInsets.only(bottom: _s2),
                child: _buildTile(doc),
              ),
            _AddPersonTile(onTap: () => _showContactSheet()),
          ],
        );
      },
    );
  }

  Widget _buildTile(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final contact = doc.data();
    final name = contact['name']?.toString() ?? 'Unnamed contact';
    final relationship = contact['relationship']?.toString() ?? '';
    final phone = contact['phone']?.toString() ?? '';
    // One short line: relationship if there is one, otherwise the number.
    final subtitle = relationship.isNotEmpty ? relationship : phone;
    final selected = selectedContactIds.contains(doc.id);

    return _ContactTile(
      name: name,
      subtitle: subtitle,
      selected: selected,
      onTap: () => setState(() {
        if (selected) {
          selectedContactIds.remove(doc.id);
        } else {
          selectedContactIds.add(doc.id);
        }
      }),
      onEdit: () => _showContactSheet(contactId: doc.id, contact: contact),
      onDelete: () => _deleteContact(doc.id, name),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Models
// ─────────────────────────────────────────────────────────────────────────────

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

// ─────────────────────────────────────────────────────────────────────────────
// Page components
// ─────────────────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionTitle(this.title, {this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: trailing == null ? 0 : _minTap),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Circle with the person's initials. Selected state inverts the colours
/// (cross-fades instead of snapping).
class _Avatar extends StatelessWidget {
  final String name;
  final bool selected;
  final double size;

  const _Avatar({required this.name, this.selected = false, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: _dur(context),
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? p.pr : p.soft,
          shape: BoxShape.circle,
        ),
        child: Text(
          _initials(name),
          style: TextStyle(
            fontSize: size * 0.36,
            fontWeight: FontWeight.w700,
            color: selected ? p.pi : p.pr,
          ),
        ),
      ),
    );
  }
}

/// Selectable contact card. Selection is shown by border, fill AND a check
/// icon (never colour alone). The whole card is the tap target; the ⋮ menu is
/// a separate 48dp target. Border width is constant so nothing shifts.
class _ContactTile extends StatelessWidget {
  final String name;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ContactTile({
    required this.name,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return AnimatedContainer(
      duration: _dur(context),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? p.soft : p.sf,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? p.pr : p.ln, width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          checked: selected,
          label: name,
          hint: subtitle.isEmpty ? null : subtitle,
          excludeSemantics: true,
          onTap: onTap,
          customSemanticsActions: {
            CustomSemanticsAction(label: 'Edit'): onEdit,
            CustomSemanticsAction(label: 'Remove'): onDelete,
          },
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(_s3, _s2, _s1, _s2),
                child: Row(
                  children: [
                    _Avatar(name: name, selected: selected),
                    const SizedBox(width: _s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: p.ink,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.3,
                                color: p.mu,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ExcludeSemantics(
                      child: Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 24,
                        color: selected ? p.pr : p.mu,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'More options for $name',
                      icon: Icon(Icons.more_vert_rounded, color: p.mu),
                      onSelected: (action) {
                        if (action == 'edit') onEdit();
                        if (action == 'delete') onDelete();
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 20),
                              SizedBox(width: _s3),
                              Text('Edit'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 20),
                              SizedBox(width: _s3),
                              Text('Remove'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "+ Add person" row at the end of the list.
class _AddPersonTile extends StatelessWidget {
  final VoidCallback onTap;

  const _AddPersonTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Semantics(
      button: true,
      label: 'Add trusted person',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.ln),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.person_add_alt_1_rounded, size: 20, color: p.pr),
                const SizedBox(width: _s2),
                Text(
                  'Add person',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.pr,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Friendly empty state with one clear action.
class _EmptyContacts extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyContacts({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.sf,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.ln),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ExcludeSemantics(
              child: Container(
                width: 56,
                height: 56,
                decoration:
                    BoxDecoration(color: p.soft, shape: BoxShape.circle),
                child:
                    Icon(Icons.people_outline_rounded, size: 28, color: p.pr),
              ),
            ),
          ),
          const SizedBox(height: _s3),
          Text(
            'Add someone you trust',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const SizedBox(height: _s4),
          KButton('Add person', onAdd),
        ],
      ),
    );
  }
}

class _InfoMessage extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoMessage({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(_s4),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.ln),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 20, color: p.mu)),
          const SizedBox(width: _s3),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, height: 1.4, color: p.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Loading placeholder with the same height as real rows (no layout jump).
class _ContactsSkeleton extends StatelessWidget {
  const _ContactsSkeleton();

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: p.ln,
            borderRadius: BorderRadius.circular(6),
          ),
        );

    Widget row() => Container(
          height: 68,
          margin: const EdgeInsets.only(bottom: _s2),
          padding: const EdgeInsets.symmetric(horizontal: _s3),
          decoration: BoxDecoration(
            color: p.sf,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.ln, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: p.ln, shape: BoxShape.circle),
              ),
              const SizedBox(width: _s3),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(140, 14),
                  const SizedBox(height: 8),
                  bar(100, 12),
                ],
              ),
            ],
          ),
        );

    return Semantics(
      liveRegion: true,
      label: 'Loading your trusted people',
      child: ExcludeSemantics(
        child: _Pulse(child: Column(children: [row(), row()])),
      ),
    );
  }
}

/// The message as one tappable quote card. Tap anywhere to edit.
class _MessageCard extends StatelessWidget {
  final String message;
  final bool edited;
  final VoidCallback onEdit;
  final VoidCallback onRestore;

  const _MessageCard({
    required this.message,
    required this.edited,
    required this.onEdit,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Container(
      decoration: BoxDecoration(
        color: p.sf,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.ln),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: 'Edit message',
              hint: message,
              excludeSemantics: true,
              onTap: onEdit,
              child: InkWell(
                onTap: onEdit,
                child: Padding(
                  padding: const EdgeInsets.all(_s4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _Quote(message, maxLines: 3)),
                      const SizedBox(width: _s3),
                      ExcludeSemantics(
                        child: Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: p.pr,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (edited)
              Padding(
                padding: const EdgeInsets.fromLTRB(_s4, 0, _s1, _s1),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _s2,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.soft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Edited',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.pr,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _InlineAction(
                      icon: Icons.restart_alt_rounded,
                      label: 'Reset',
                      onTap: onRestore,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Quote block: accent bar + readable (non-italic) text.
class _Quote extends StatelessWidget {
  final String text;
  final int? maxLines;

  const _Quote(this.text, {this.maxLines});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    return Container(
      padding: const EdgeInsets.only(left: _s3, top: 2, bottom: 2),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: p.pr, width: 3)),
      ),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: TextStyle(fontSize: 15, height: 1.5, color: p.ink),
      ),
    );
  }
}

/// Text-style action with a 48dp hit area. Null [onTap] = disabled.
class _InlineAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const _InlineAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final color = onTap == null ? p.mu : p.pr;

    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _minTap,
            minWidth: _minTap,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _s3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Replaces the form while SMS composers are opened one at a time.
/// Statuses say "Opened" (not "Sent") because KALMA cannot verify delivery.
class _SendProgressCard extends StatelessWidget {
  final List<_SelectedTrustedPerson> recipients;
  final int index;
  final bool busy;
  final VoidCallback onNext;
  final VoidCallback onStop;
  final VoidCallback onReopen;

  const _SendProgressCard({
    required this.recipients,
    required this.index,
    required this.busy,
    required this.onNext,
    required this.onStop,
    required this.onReopen,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final total = recipients.length;
    final i = index.clamp(0, total - 1);
    final current = recipients[i];
    final isLast = i + 1 >= total;

    return Container(
      padding: const EdgeInsets.all(_s4),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.pr, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Avatar(name: current.name, selected: true, size: 48),
              const SizedBox(width: _s3),
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: p.ink,
                        ),
                      ),
                      if (total > 1)
                        Text(
                          '${i + 1} of $total',
                          style: TextStyle(fontSize: 13, color: p.mu),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (total > 1) ...[
            const SizedBox(height: _s3),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (i + 1) / total),
                duration: _dur(context, 300),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  color: p.pr,
                  backgroundColor: p.ln,
                ),
              ),
            ),
            const SizedBox(height: _s3),
            for (var r = 0; r < total; r++)
              _RecipientRow(
                name: recipients[r].name,
                state: r < i
                    ? _RowState.opened
                    : r == i
                        ? _RowState.now
                        : _RowState.waiting,
              ),
          ],
          const SizedBox(height: _s3),
          Text(
            'Send the SMS, then come back.',
            style: TextStyle(fontSize: 14, height: 1.4, color: p.ink),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: _InlineAction(
              icon: Icons.refresh_rounded,
              label: 'Reopen SMS',
              semanticLabel: 'Open ${current.name}’s message again',
              onTap: busy ? null : onReopen,
            ),
          ),
          const SizedBox(height: _s2),
          BtnRow(
            KButton('Stop', onStop, ghost: true),
            KButton(
              busy
                  ? 'Opening...'
                  : isLast
                      ? 'Finish'
                      : 'Next',
              busy ? () {} : onNext,
            ),
          ),
        ],
      ),
    );
  }
}

enum _RowState { opened, now, waiting }

class _RecipientRow extends StatelessWidget {
  final String name;
  final _RowState state;

  const _RecipientRow({required this.name, required this.state});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final isNow = state == _RowState.now;

    final icon = switch (state) {
      _RowState.opened => Icons.check_circle_rounded,
      _RowState.now => Icons.sms_outlined,
      _RowState.waiting => Icons.radio_button_unchecked_rounded,
    };
    final status = switch (state) {
      _RowState.opened => 'Opened',
      _RowState.now => 'Now',
      _RowState.waiting => '',
    };

    return Semantics(
      label: '$name, ${status.isEmpty ? 'waiting' : status}',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: _s2, vertical: _s2),
        decoration: BoxDecoration(
          color: isNow ? p.sf : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: state == _RowState.waiting ? p.mu : p.pr,
            ),
            const SizedBox(width: _s3),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: isNow ? FontWeight.w700 : FontWeight.w500,
                  color: p.ink,
                ),
              ),
            ),
            const SizedBox(width: _s2),
            Text(status, style: TextStyle(fontSize: 13, color: p.mu)),
          ],
        ),
      ),
    );
  }
}

/// Calm closing state. No claim that messages were delivered.
class _DoneCard extends StatelessWidget {
  final VoidCallback onDone;
  final VoidCallback onAgain;

  const _DoneCard({required this.onDone, required this.onAgain});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Container(
      padding: const EdgeInsets.all(_s6),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.ln),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ExcludeSemantics(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: p.sf, shape: BoxShape.circle),
                child: Icon(Icons.favorite_rounded, size: 30, color: p.pr),
              ),
            ),
          ),
          const SizedBox(height: _s4),
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              'You reached out.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
          ),
          const SizedBox(height: _s1),
          Text(
            'Be gentle with yourself.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.4, color: p.mu),
          ),
          const SizedBox(height: _s6),
          KButton('Done', onDone),
          const SizedBox(height: _s2),
          Align(
            alignment: Alignment.center,
            child: _InlineAction(
              icon: Icons.refresh_rounded,
              label: 'Reach someone else',
              onTap: onAgain,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bottom sheets (keyboard-safe)
// ─────────────────────────────────────────────────────────────────────────────

class _SheetBody extends StatelessWidget {
  final String title;
  final Widget child;

  const _SheetBody({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(_s4, 0, _s4, _s4),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxW),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
                const SizedBox(height: _s4),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Edit the support message. Empty-message error is shown inline.
class _MessageSheet extends StatefulWidget {
  final String initial;
  final String defaultMessage;

  const _MessageSheet({required this.initial, required this.defaultMessage});

  @override
  State<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends State<_MessageSheet> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final t = _c.text.trim();
    if (t.isEmpty) {
      setState(() => _error = 'Write something first.');
      return;
    }
    Navigator.of(context).pop(t);
  }

  void _restore() {
    final d = widget.defaultMessage;
    setState(() {
      _error = null;
      _c.value = TextEditingValue(
        text: d,
        selection: TextSelection.collapsed(offset: d.length),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return _SheetBody(
      title: 'Your message',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _c,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(fontSize: 16, height: 1.4, color: p.ink),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: kInput(context, 'Message').copyWith(
              hintText: 'Write a message...',
              errorText: _error,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _InlineAction(
              icon: Icons.restart_alt_rounded,
              label: 'Reset',
              onTap: _restore,
            ),
          ),
          const SizedBox(height: _s2),
          BtnRow(
            KButton('Cancel', () => Navigator.of(context).pop(), ghost: true),
            KButton('Save', _save),
          ),
        ],
      ),
    );
  }
}

/// Add / edit a trusted person (validation unchanged).
class _TrustedContactSheet extends StatefulWidget {
  const _TrustedContactSheet({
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
  State<_TrustedContactSheet> createState() => _TrustedContactSheetState();
}

class _TrustedContactSheetState extends State<_TrustedContactSheet> {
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
    final p = KPalette.of(context);

    return _SheetBody(
      title: widget.isEditing ? 'Edit person' : 'Add person',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: !widget.isEditing,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(fontSize: 16, color: p.ink),
              decoration: kInput(context, 'Full name'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Please enter a name.'
                  : null,
            ),
            const SizedBox(height: _s3),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              style: TextStyle(fontSize: 16, color: p.ink),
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
                  return 'Use 11 digits starting with 09.';
                }

                return null;
              },
            ),
            const SizedBox(height: _s3),
            TextFormField(
              controller: _relationshipController,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(fontSize: 16, color: p.ink),
              decoration: kInput(context, 'Relationship (optional)'),
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: _s4),
            BtnRow(
              KButton('Cancel', () => Navigator.of(context).pop(), ghost: true),
              KButton('Save', _submit),
            ),
          ],
        ),
      ),
    );
  }
}

/// Final check before opening the first SMS composer.
class _ReviewSheet extends StatelessWidget {
  final List<_SelectedTrustedPerson> recipients;
  final String message;

  const _ReviewSheet({required this.recipients, required this.message});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);
    final n = recipients.length;

    return _SheetBody(
      title: n == 1
          ? 'Send to ${_firstName(recipients.first.name)}?'
          : 'Send to $n people?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final person in recipients)
            Padding(
              padding: const EdgeInsets.only(bottom: _s2),
              child: Row(
                children: [
                  _Avatar(name: person.name, size: 36),
                  const SizedBox(width: _s3),
                  Expanded(
                    child: Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
                  ),
                  if (person.phone.isEmpty)
                    Text(
                      'No number',
                      style: TextStyle(fontSize: 13, color: p.mu),
                    ),
                ],
              ),
            ),
          const SizedBox(height: _s2),
          _Quote(message),
          const SizedBox(height: _s3),
          Text(
            n > 1 ? 'Opens one SMS at a time.' : 'Opens your messaging app.',
            style: TextStyle(fontSize: 13, height: 1.4, color: p.mu),
          ),
          const SizedBox(height: _s4),
          BtnRow(
            KButton(
              'Cancel',
              () => Navigator.of(context).pop(false),
              ghost: true,
            ),
            KButton('Continue', () => Navigator.of(context).pop(true)),
          ),
        ],
      ),
    );
  }
}

/// Gentle opacity pulse. Doesn't run at all when the user has reduced motion
/// enabled (the controller is stopped, not just ignored).
class _Pulse extends StatefulWidget {
  final Widget child;

  const _Pulse({required this.child});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final Animation<double> _opacity = Tween<double>(begin: 0.45, end: 1)
      .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_reduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) return widget.child;
    return FadeTransition(opacity: _opacity, child: widget.child);
  }
}
