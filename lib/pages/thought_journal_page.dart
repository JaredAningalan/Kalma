import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/wellness_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

class ThoughtJournalPage extends StatelessWidget {
  const ThoughtJournalPage({super.key});

  String _formatDateTime(dynamic timestamp) {
    if (timestamp is! Timestamp) {
      return 'Saving date...';
    }

    final date = timestamp.toDate().toLocal();

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$day/$month/$year at $hour:$minute';
  }

  void _openEditor(
    BuildContext context, {
    String? entryId,
    String title = '',
    String content = '',
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => JournalEditorPage(
          entryId: entryId,
          initialTitle: title,
          initialContent: content,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    String entryId,
  ) async {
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
              Icons.delete_outline_rounded,
              size: 28,
              color: cs.error,
            ),
          ),
          title: const Text(
            'Delete journal entry?',
            textAlign: TextAlign.center,
          ),
          content: const Text(
            'This entry will be permanently deleted. '
            'This action cannot be undone.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowAlignment: OverflowBarAlignment.center,
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(110, 48),
              ),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep entry'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
                minimumSize: const Size(110, 48),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await WellnessService.instance.deleteJournalEntry(entryId);

      if (!context.mounted) return;

      showToast(context, 'Journal entry deleted.');
    } catch (e) {
      if (!context.mounted) return;

      showToast(context, 'Unable to delete the entry. Please try again.');
    }
  }

  // Icon-in-circle block shared by the empty and error states.
  Widget _stateBlock(
    KPalette colors, {
    required IconData icon,
    required String title,
    required String body,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: colors.sf,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.ln),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: colors.soft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: colors.pr),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.45,
              color: colors.mu,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaRow(KPalette colors, IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: ExcludeSemantics(
            child: Icon(icon, size: 15, color: colors.mu),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.3,
              color: colors.mu,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = KPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () {
                AppRouter.instance.go(KPage.home);
              },
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back to Home',
            ),
            const Expanded(
              child: Text(
                'Thought Journal',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const H1('Your personal space'),
        const SizedBox(height: 8),
        const Sub(
          'Write down your thoughts, feelings, or anything '
          'you want to remember. Take your time.',
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'New Journal Entry',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        const CardTitle('Your Entries'),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: WellnessService.instance.journalEntries(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _stateBlock(
                colors,
                icon: Icons.cloud_off_rounded,
                title: 'Couldn\'t load your entries',
                body: 'Unable to load your journal entries. '
                    'Please check your connection and try again.',
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return Padding(
                padding: const EdgeInsets.all(40),
                child: Center(
                  child: Semantics(
                    label: 'Loading journal entries',
                    child: const CircularProgressIndicator(),
                  ),
                ),
              );
            }

            final entries = snapshot.data?.docs ?? [];

            if (entries.isEmpty) {
              return _stateBlock(
                colors,
                icon: Icons.menu_book_rounded,
                title: 'Your journal is waiting.',
                body: 'Your saved reflections will appear here. '
                    'Start by creating your first entry.',
              );
            }

            return Column(
              children: [
                for (final doc in entries)
                  Builder(
                    builder: (context) {
                      final data = doc.data();

                      final title = data['title'] as String? ?? 'Untitled';

                      final content = data['content'] as String? ?? '';

                      final createdAt = data['createdAt'];
                      final updatedAt = data['updatedAt'] ?? createdAt;

                      final errorColor = Theme.of(context).colorScheme.error;

                      void edit() => _openEditor(
                            context,
                            entryId: doc.id,
                            title: title,
                            content: content,
                          );

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: colors.sf,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: colors.ln),
                          ),
                          // Tapping anywhere on the card opens it for editing.
                          child: InkWell(
                            onTap: edit,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(18, 8, 6, 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Padding(
                                          padding:
                                              const EdgeInsets.only(top: 6),
                                          child: Text(
                                            title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: colors.ink,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 17,
                                              height: 1.3,
                                            ),
                                          ),
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        tooltip: 'Entry options',
                                        icon: Icon(
                                          Icons.more_vert_rounded,
                                          color: colors.mu,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        onSelected: (value) {
                                          if (value == 'edit') {
                                            edit();
                                          } else if (value == 'delete') {
                                            _confirmDelete(context, doc.id);
                                          }
                                        },
                                        itemBuilder: (context) => [
                                          const PopupMenuItem(
                                            value: 'edit',
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.edit_outlined,
                                                  size: 20,
                                                ),
                                                SizedBox(width: 12),
                                                Text('Edit'),
                                              ],
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'delete',
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 20,
                                                  color: errorColor,
                                                ),
                                                const SizedBox(width: 12),
                                                Text(
                                                  'Delete',
                                                  style: TextStyle(
                                                    color: errorColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: Text(
                                      content,
                                      maxLines: 4,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        height: 1.5,
                                        color: colors.mu,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: colors.soft,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        children: [
                                          _metaRow(
                                            colors,
                                            Icons.calendar_today_outlined,
                                            'Created: '
                                            '${_formatDateTime(createdAt)}',
                                          ),
                                          const SizedBox(height: 6),
                                          _metaRow(
                                            colors,
                                            Icons.update_rounded,
                                            'Last updated: '
                                            '${_formatDateTime(updatedAt)}',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------
// JOURNAL EDITOR
// This is a separate route, so it has its own Scaffold.
// ------------------------------------------------------------

class JournalEditorPage extends StatefulWidget {
  final String? entryId;
  final String initialTitle;
  final String initialContent;

  const JournalEditorPage({
    super.key,
    this.entryId,
    this.initialTitle = '',
    this.initialContent = '',
  });

  @override
  State<JournalEditorPage> createState() => _JournalEditorPageState();
}

class _JournalEditorPageState extends State<JournalEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;

  bool _saving = false;

  bool get _isEditing => widget.entryId != null;

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(
      text: widget.initialTitle,
    );

    _contentController = TextEditingController(
      text: widget.initialContent,
    );
  }

  Future<void> _saveEntry() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty || content.isEmpty) {
      showToast(
        context,
        'Please enter both a title and your thoughts.',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    try {
      if (_isEditing) {
        await WellnessService.instance.updateJournalEntry(
          entryId: widget.entryId!,
          title: title,
          content: content,
        );
      } else {
        await WellnessService.instance.saveJournalEntry(
          title: title,
          content: content,
        );
      }

      if (!mounted) return;

      showToast(
        context,
        _isEditing ? 'Journal entry updated.' : 'Journal entry saved.',
      );

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;

      showToast(
        context,
        'Unable to save your entry. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(
    KPalette colors, {
    required String hint,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: colors.mu),
      filled: true,
      fillColor: colors.sf,
      contentPadding: const EdgeInsets.all(16),
      alignLabelWithHint: true,
      border: border(colors.ln),
      enabledBorder: border(colors.ln),
      disabledBorder: border(colors.ln),
      focusedBorder: border(colors.pr, 2),
    );
  }

  Widget _label(KPalette colors, String text) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 16,
        color: colors.ink,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = KPalette.of(context);

    return PopScope(
      // Don't let a back swipe interrupt a save in progress.
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isEditing ? 'Edit Entry' : 'New Journal Entry',
          ),
        ),
        body: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusScope.of(context).unfocus(),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label(colors, 'Give your reflection a title'),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _titleController,
                    enabled: !_saving,
                    maxLength: 80,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _fieldDecoration(
                      colors,
                      hint: 'e.g. A challenging day',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label(colors, 'What is on your mind?'),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _contentController,
                    enabled: !_saving,
                    minLines: 9,
                    maxLines: 14,
                    maxLength: 5000,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 16, height: 1.5),
                    decoration: _fieldDecoration(
                      colors,
                      hint: 'Write freely. This is your personal space...',
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _saving ? null : _saveEntry,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: _saving
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Saving...',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        : const Text(
                            'Save Entry',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: colors.mu,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Your journal is private to your account.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: colors.mu),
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
    );
  }
}
