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
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete journal entry?'),
        content: const Text(
          'This entry will be permanently deleted. '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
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
            icon: const Icon(Icons.add),
            label: const Text('New Journal Entry'),
          ),
        ),
        const SizedBox(height: 24),
        const CardTitle('Your Entries'),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: WellnessService.instance.journalEntries(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Unable to load your journal entries. '
                  'Please check your connection and try again.',
                  textAlign: TextAlign.center,
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(30),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            final entries = snapshot.data?.docs ?? [];

            if (entries.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colors.sf,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.ln),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 54,
                      color: colors.pr,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Your journal is waiting.',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your saved reflections will appear here. '
                      'Start by creating your first entry.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.mu),
                    ),
                  ],
                ),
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

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        color: colors.sf,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: TextStyle(
                                        color: colors.ink,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (value) {
                                      if (value == 'edit') {
                                        _openEditor(
                                          context,
                                          entryId: doc.id,
                                          title: title,
                                          content: content,
                                        );
                                      } else if (value == 'delete') {
                                        _confirmDelete(context, doc.id);
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Delete'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                content,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: colors.mu),
                              ),
                              const SizedBox(height: 14),
                              Divider(color: colors.ln),
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 15,
                                    color: colors.mu,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Created: ${_formatDateTime(createdAt)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.mu,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.update,
                                    size: 15,
                                    color: colors.mu,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Last updated: ${_formatDateTime(updatedAt)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.mu,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Edit Entry' : 'New Journal Entry',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Give your reflection a title',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleController,
                maxLength: 80,
                decoration: const InputDecoration(
                  hintText: 'e.g. A challenging day',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'What is on your mind?',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _contentController,
                maxLines: 12,
                maxLength: 5000,
                decoration: const InputDecoration(
                  hintText: 'Write freely. This is your personal space...',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _saveEntry,
                  child: Text(
                    _saving ? 'Saving...' : 'Save Entry',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  'Your journal is private to your account.',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
