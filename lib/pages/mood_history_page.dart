import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => AppRouter.instance.go(KPage.home),
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Back to Home',
            ),
            const Expanded(
              child: Text(
                'Mood History & Insights',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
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
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Unable to load your mood history. '
                    'Please check your connection and try again.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            final records = snapshot.data?.docs ?? [];

            if (records.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  children: [
                    Icon(
                      Icons.insights_outlined,
                      size: 64,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'No mood records yet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Complete your first daily mood check-in '
                      'to start seeing your emotional patterns.',
                      textAlign: TextAlign.center,
                    ),
                  ],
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
                const Text(
                  'Your emotional journey',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'A look at the moods you have recorded.',
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryCard(
                        title: 'Check-ins',
                        value: '${records.length}',
                        icon: Icons.calendar_month,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SummaryCard(
                        title: 'Average intensity',
                        value: '${averageIntensity.toStringAsFixed(1)}/5',
                        icon: Icons.favorite_outline,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                const Text(
                  'Mood frequency',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: moodCounts.entries.map((entry) {
                        final percentage = entry.value / records.length;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${_moodEmoji(entry.key)} '
                                    '${entry.key}',
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${entry.value} '
                                    '(${(percentage * 100).round()}%)',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: percentage,
                                  minHeight: 9,
                                  backgroundColor:
                                      Theme.of(context).dividerColor,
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
                ),
                const SizedBox(height: 28),
                const Text(
                  'Intensity over recent check-ins',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Each point represents a saved check-in, '
                  'from oldest to newest.',
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      height: 190,
                      child: _IntensityChart(
                        values: chartValues,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Your mood timeline',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ...records.map((record) {
                  final data = record.data();
                  final mood = data['mood'] as String? ?? 'Unknown';
                  final note = data['note'] as String? ?? '';
                  final intensity = data['intensity'] ?? 0;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: CircleAvatar(
                        backgroundColor: _moodColor(mood).withValues(
                          alpha: 0.15,
                        ),
                        child: Text(
                          _moodEmoji(mood),
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                      title: Text(
                        mood,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatDate(data['createdAt']),
                            ),
                            const SizedBox(height: 5),
                            Text('Intensity: $intensity/5'),
                            if (note.trim().isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Text(note),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 25),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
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
    if (values.isEmpty) {
      return const Center(
        child: Text('No intensity data available.'),
      );
    }

    return CustomPaint(
      painter: _IntensityChartPainter(
        values: values,
        lineColor: Theme.of(context).colorScheme.primary,
        gridColor: Theme.of(context).dividerColor,
        textColor: Theme.of(context).colorScheme.onSurface,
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
          fontSize: 10,
        ),
      );

      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(0, y - textPainter.height / 2),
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

      canvas.drawPath(path, linePaint);
    }

    for (final point in points) {
      canvas.drawCircle(point, 4, pointPaint);
    }

    textPainter.text = TextSpan(
      text: 'Oldest',
      style: TextStyle(
        color: textColor,
        fontSize: 10,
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
        fontSize: 10,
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
