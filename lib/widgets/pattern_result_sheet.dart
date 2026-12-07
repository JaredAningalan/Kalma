import 'package:flutter/material.dart';

import '../services/pattern_model.dart';
import '../services/pattern_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import 'common.dart';

/// Bottom sheet shown after a check-in with pattern cards: the pattern,
/// "you're not alone" share, matched tools, and a support link when needed.
/// Pops with the page the person chose, or null for Done.
class PatternResultSheet extends StatelessWidget {
  final PatternModel model;
  final PatternResult result;
  final bool showSupport;

  const PatternResultSheet({
    super.key,
    required this.model,
    required this.result,
    this.showSupport = false,
  });

  static Future<KPage?> show(
    BuildContext context, {
    required PatternModel model,
    required PatternResult result,
    bool showSupport = false,
  }) {
    return showModalBottomSheet<KPage>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KPalette.of(context).sf,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PatternResultSheet(
        model: model,
        result: result,
        showSupport: showSupport,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = KPalette.of(context);
    final r = result;
    final suggestion = model.suggestions[r.pattern];
    final tools = PatternService.toolsFor(suggestion?.tools ?? const []);
    final oneIn = model.oneInYoungAsean[r.pattern];
    final title = r.confident
        ? r.pattern
        : 'Somewhere between ${r.pattern} and ${r.runnerUp}';

    final muted = colors.ink.withValues(alpha: 0.75);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.ln,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('YOUR WEEK, AS A PATTERN',
                style: TextStyle(
                  color: colors.pr,
                  fontSize: 12,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                )),
            const SizedBox(height: 6),
            H1(title),
            if (suggestion != null) Sub(suggestion.message),
            if (oneIn != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.soft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.groups_rounded, color: colors.pr, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${r.pattern == 'Mostly okay' ? '' : "You're not alone. "}'
                        'About 1 in $oneIn young people in ASEAN have a week '
                        'like this.',
                        style: TextStyle(
                          color: colors.ink,
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (tools.isNotEmpty) ...[
              const SizedBox(height: 20),
              const CardTitle('Might help'),
              const SizedBox(height: 8),
              for (final t in tools)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(context).pop(t.destination),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: colors.ln),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(t.icon, color: colors.pr, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.title,
                                      style: TextStyle(
                                        color: colors.ink,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      )),
                                  const SizedBox(height: 2),
                                  Text(t.description,
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 12.5,
                                        height: 1.35,
                                      )),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: muted),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
            if (showSupport) ...[
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(KPage.safety),
                icon: const Icon(Icons.favorite_rounded, size: 18),
                label: const Text('Need someone now? See support options'),
              ),
            ],
            const SizedBox(height: 12),
            KButton('Done', () => Navigator.of(context).pop()),
            const SizedBox(height: 10),
            Text(
              'Based on 34,000 responses to the DASS-42 questionnaire. '
              'This describes a common pattern, not a diagnosis.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 11.5, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
