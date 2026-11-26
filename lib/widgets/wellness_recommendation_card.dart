import 'package:flutter/material.dart';

import '../services/recommendation_service.dart';
import '../services/wellness_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import 'common.dart';

class WellnessRecommendationCard extends StatelessWidget {
  const WellnessRecommendationCard({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = KPalette.of(context);

    return FutureBuilder(
      future: WellnessService.instance.latestMood(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const KCard(
            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return const KCard(
            child: Sub(
              'Unable to load your recommendations. Please try again later.',
            ),
          );
        }

        final moodDocument = snapshot.data;

        if (moodDocument == null || !moodDocument.exists) {
          return KCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CardTitle('Your wellness suggestions'),
                const Sub(
                  'Complete your first mood check-in to receive '
                  'personalized wellness suggestions.',
                ),
                const SizedBox(height: 12),
                KButton(
                  'Start Mood Check-in',
                  () => AppRouter.instance.go(KPage.moodCheckin),
                ),
              ],
            ),
          );
        }

        final data = moodDocument.data();
        final mood = data['mood'] as String? ?? 'Okay';
        final intensity = (data['intensity'] as num?)?.toInt() ?? 3;

        final recommendations = RecommendationService.generate(
          mood: mood,
          intensity: intensity,
        );

        return KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: CardTitle('Your wellness suggestions'),
                  ),
                ],
              ),
              const Sub('Based on your latest mood check-in.'),
              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.pr.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.mood_outlined, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Latest mood: $mood',
                            style: TextStyle(
                              color: palette.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Intensity: $intensity / 5',
                            style: TextStyle(
                              color: palette.mu,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              Sub(
                RecommendationService.intensityMessage(intensity),
                size: 13,
              ),

              const SizedBox(height: 14),

              for (final recommendation in recommendations)
                _RecommendationTile(
                  recommendation: recommendation,
                  color: palette.pr,
                  textColor: palette.ink,
                  mutedColor: palette.mu,
                ),

              const SizedBox(height: 6),

              const Note(
                'These suggestions are optional wellness activities, '
                'not a diagnosis or substitute for professional care.',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RecommendationTile extends StatelessWidget {
  final WellnessRecommendation recommendation;
  final Color color;
  final Color textColor;
  final Color mutedColor;

  const _RecommendationTile({
    required this.recommendation,
    required this.color,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () {
            AppRouter.instance.go(recommendation.destination);
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: mutedColor.withValues(alpha: 0.25)),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Icon(
                  recommendation.icon,
                  color: color,
                  size: 25,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recommendation.title,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        recommendation.description,
                        style: TextStyle(
                          color: mutedColor,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: mutedColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
