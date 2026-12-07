import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/pattern_model.dart';
import '../services/pattern_service.dart';
import '../services/wellness_service.dart';
import '../state/app_state.dart';

class MoodHistoryPage extends StatelessWidget {
  const MoodHistoryPage({super.key});

  Color _moodColor(String mood) {
    switch (mood.toLowerCase()) {
      case 'happy':
      case 'grateful':
        return Colors.orange;
      case 'calm':
        return Colors.teal;
      case 'okay':
        return Colors.blue;
      case 'anxious':
      case 'overwhelmed':
        return Colors.deepPurple;
      case 'sad':
        return Colors.indigo;
      case 'angry':
        return Colors.red;
      case 'tired':
        return Colors.blueGrey;
      default:
        return Colors.grey;
    }
  }

  String _moodEmoji(String mood) {
    switch (mood.toLowerCase()) {
      case 'happy':
        return '😊';
      case 'calm':
        return '😌';
      case 'grateful':
        return '🥰';
      case 'okay':
        return '🙂';
      case 'anxious':
        return '😟';
      case 'sad':
        return '😢';
      case 'angry':
        return '😠';
      case 'overwhelmed':
        return '😣';
      case 'tired':
        return '😴';
      default:
        return '💭';
    }
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp is! Timestamp) {
      return 'Recently recorded';
    }

    final date = timestamp.toDate().toLocal();

    return '${date.day}/${date.month}/${date.year} '
        'at ${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------------------------
  // Shared visual helpers (theme-driven, no hardcoded surface colours)
  // ---------------------------------------------------------------------------

  Widget _surface(BuildContext context, Widget child, {EdgeInsets? padding}) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: child,
    );
  }

  /// Weekly experience patterns + trend (rule: compare recent vs earlier
  /// heaviness). Hidden until the person has used the check-in cards.
  List<Widget> _patternSection(
    BuildContext context,
    List<Map<String, dynamic>> patterns,
  ) {
    if (patterns.isEmpty) return const [];

    final cs = Theme.of(context).colorScheme;
    final trend = PatternService.trendOf(patterns);
    final icon = switch (trend) {
      PatternTrend.lighter => Icons.trending_down_rounded,
      PatternTrend.heavier => Icons.trending_up_rounded,
      PatternTrend.steady => Icons.trending_flat_rounded,
      null => Icons.hourglass_empty_rounded,
    };

    final counts = <String, int>{};
    for (final r in patterns) {
      final name = r['pattern'] as String;
      counts[name] = (counts[name] ?? 0) + 1;
    }
    final latest = patterns.first;

    return [
      const SizedBox(height: 28),
      _sectionTitle(context, 'Your weekly patterns'),
      const SizedBox(height: 6),
      Text(
        'From the cards you tapped during check-ins.',
        style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      _surface(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: cs.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        PatternService.trendLabel(trend),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Latest: ${latest['pattern']}',
                        style: TextStyle(
                          fontSize: 14,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in counts.entries)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${e.key} × ${e.value}',
                      style: TextStyle(fontSize: 13, color: cs.onSurface),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  Widget _stateMessage(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
  }) {
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: cs.primary),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.45,
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => AppRouter.instance.go(KPage.home),
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back to Home',
            ),
            const Expanded(
              child: Text(
                'Mood History & Insights',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: WellnessService.instance.moodHistory(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: _stateMessage(
                  context,
                  icon: Icons.cloud_off_rounded,
                  title: 'Couldn\'t load your history',
                  body: 'Unable to load your mood history. '
                      'Please check your connection and try again.',
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(56),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            final records = snapshot.data?.docs ?? [];

            if (records.isEmpty) {
              return Center(
                child: _stateMessage(
                  context,
                  icon: Icons.insights_rounded,
                  title: 'No mood records yet',
                  body: 'Complete your first daily mood check-in '
                      'to start seeing your emotional patterns.',
                ),
              );
            }

            final moodCounts = <String, int>{};

            for (final record in records) {
              final mood = record.data()['mood'] as String? ?? 'Unknown';

              moodCounts[mood] = (moodCounts[mood] ?? 0) + 1;
            }

            final intensities = records.map((record) {
              final value = record.data()['intensity'];

              if (value is num) {
                return value.toDouble();
              }

              return 0.0;
            }).toList();

            final averageIntensity =
                intensities.reduce((a, b) => a + b) / intensities.length;

            // The query returns newest first.
            // Reverse the latest 10 records for an oldest-to-newest chart.
            final chartValues = intensities.take(10).toList().reversed.toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your emotional journey',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'A look at the moods you have recorded.',
                  style: TextStyle(
                    fontSize: 15,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          title: 'Check-ins',
                          value: '${records.length}',
                          icon: Icons.calendar_month_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryCard(
                          title: 'Average intensity',
                          value: '${averageIntensity.toStringAsFixed(1)}/5',
                          icon: Icons.favorite_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
                ..._patternSection(
                  context,
                  PatternService.patternRecords(
                    records.map((r) => r.data()),
                  ),
                ),
                const SizedBox(height: 28),
                _sectionTitle(context, 'Mood frequency'),
                const SizedBox(height: 12),
                _surface(
                  context,
                  Column(
                    children: moodCounts.entries.map((entry) {
                      final percentage = entry.value / records.length;
                      final isLast = entry.key == moodCounts.keys.last;

                      return Padding(
                        padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  _moodEmoji(entry.key),
                                  style: const TextStyle(fontSize: 18),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    entry.key,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${entry.value} '
                                  '(${(percentage * 100).round()}%)',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: percentage,
                                minHeight: 10,
                                backgroundColor: cs.outlineVariant,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  _moodColor(entry.key),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 28),
                _sectionTitle(context, 'Intensity over recent check-ins'),
                const SizedBox(height: 6),
                Text(
                  'Each point represents a saved check-in, '
                  'from oldest to newest.',
                  style: TextStyle(
                    fontSize: 14,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                _surface(
                  context,
                  SizedBox(
                    height: 190,
                    child: _IntensityChart(
                      values: chartValues,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                _sectionTitle(context, 'Your mood timeline'),
                const SizedBox(height: 12),
                ...records.map((record) {
                  final data = record.data();
                  final mood = data['mood'] as String? ?? 'Unknown';
                  final note = data['note'] as String? ?? '';
                  final intensity = data['intensity'] ?? 0;
                  final color = _moodColor(mood);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            _moodEmoji(mood),
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                mood,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurface,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDate(data['createdAt']),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Intensity: $intensity/5',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ),
                              if (data['pattern'] is String) ...[
                                const SizedBox(height: 8),
                                Text(
                                  data['patternMix'] is String
                                      ? 'Week pattern: between '
                                          '${data['pattern']} and ${data['patternMix']}'
                                      : 'Week pattern: ${data['pattern']}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: cs.primary,
                                  ),
                                ),
                              ],
                              if (note.trim().isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest
                                        .withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    note,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.4,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 22, color: cs.primary),
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: cs.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _IntensityChart extends StatelessWidget {
  final List<double> values;

  const _IntensityChart({
    required this.values,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (values.isEmpty) {
      return Center(
        child: Text(
          'No intensity data available.',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
      );
    }

    return CustomPaint(
      painter: _IntensityChartPainter(
        values: values,
        lineColor: cs.primary,
        gridColor: cs.outlineVariant,
        textColor: cs.onSurfaceVariant,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _IntensityChartPainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;
  final Color gridColor;
  final Color textColor;

  _IntensityChartPainter({
    required this.values,
    required this.lineColor,
    required this.gridColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = 28.0;
    const right = 10.0;
    const top = 12.0;
    const bottom = 24.0;

    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final pointPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill;

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    for (int i = 1; i <= 5; i++) {
      final y = top + chartHeight * (1 - i / 5);

      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );

      textPainter.text = TextSpan(
        text: '$i',
        style: TextStyle(
          color: textColor,
          fontSize: 11,
        ),
      );

      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(4, y - textPainter.height / 2),
      );
    }

    final points = <Offset>[];

    for (int i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? left + chartWidth / 2
          : left + chartWidth * i / (values.length - 1);

      final intensity = values[i].clamp(1.0, 5.0);
      final y = top + chartHeight * (1 - intensity / 5);

      points.add(Offset(x, y));
    }

    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);

      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }

      // Soft fill under the line.
      final area = Path.from(path)
        ..lineTo(points.last.dx, top + chartHeight)
        ..lineTo(points.first.dx, top + chartHeight)
        ..close();

      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lineColor.withValues(alpha: 0.22),
              lineColor.withValues(alpha: 0.02),
            ],
          ).createShader(Rect.fromLTWH(left, top, chartWidth, chartHeight)),
      );

      canvas.drawPath(path, linePaint);
    }

    for (int i = 0; i < points.length; i++) {
      final isLatest = i == points.length - 1;

      if (isLatest) {
        canvas.drawCircle(
          points[i],
          9,
          Paint()..color = lineColor.withValues(alpha: 0.2),
        );
      }

      canvas.drawCircle(points[i], isLatest ? 5.5 : 4, pointPaint);
    }

    textPainter.text = TextSpan(
      text: 'Oldest',
      style: TextStyle(
        color: textColor,
        fontSize: 11,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(left, size.height - textPainter.height),
    );

    textPainter.text = TextSpan(
      text: 'Newest',
      style: TextStyle(
        color: textColor,
        fontSize: 11,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        size.width - right - textPainter.width,
        size.height - textPainter.height,
      ),
    );
  }

  @override
  bool shouldRepaint(
    covariant _IntensityChartPainter oldDelegate,
  ) {
    return oldDelegate.values != values ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.textColor != textColor;
  }
}
