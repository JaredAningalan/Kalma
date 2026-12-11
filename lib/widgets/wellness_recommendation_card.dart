import 'package:flutter/material.dart';

import '../services/recommendation_service.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';

class WellnessSuggestions extends StatelessWidget {
  final String mood;
  final int intensity;

  const WellnessSuggestions({
    super.key,
    required this.mood,
    required this.intensity,
  });

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    final recommendations = RecommendationService.generate(
      mood: mood,
      intensity: intensity,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          RecommendationService.intensityMessage(intensity, mood: mood),
          style: TextStyle(
            color: p.mu,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 12),
        for (final recommendation in recommendations)
          _RecommendationTile(recommendation: recommendation),
        Text(
          'Optional wellness activities, not a diagnosis or '
          'a substitute for professional care.',
          style: TextStyle(
            color: p.mu,
            fontSize: 11,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _RecommendationTile extends StatelessWidget {
  final WellnessRecommendation recommendation;

  const _RecommendationTile({required this.recommendation});

  @override
  Widget build(BuildContext context) {
    final p = KPalette.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => AppRouter.instance.go(recommendation.destination),
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              border: Border.all(color: p.ln),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Icon(recommendation.icon, color: p.pr, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recommendation.title,
                        style: TextStyle(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        recommendation.description,
                        style: TextStyle(
                          color: p.mu,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.mu),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
