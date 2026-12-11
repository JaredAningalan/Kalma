import 'package:flutter/material.dart';

import '../state/app_state.dart';

class WellnessRecommendation {
  final String title;
  final String description;
  final IconData icon;
  final KPage destination;

  const WellnessRecommendation({
    required this.title,
    required this.description,
    required this.icon,
    required this.destination,
  });
}

class RecommendationService {
  RecommendationService._();

  static List<WellnessRecommendation> generate({
    required String mood,
    required int intensity,
  }) {
    switch (mood.toLowerCase()) {
      case 'anxious':
        return [
          const WellnessRecommendation(
            title: 'Take a breathing break',
            description: 'Try a few slow, comfortable breaths.',
            icon: Icons.air_rounded,
            destination: KPage.sandali,
          ),
          const WellnessRecommendation(
            title: 'Organize your thoughts',
            description: 'Write down what is worrying you.',
            icon: Icons.edit_note_rounded,
            destination: KPage.linawin,
          ),
          const WellnessRecommendation(
            title: 'Reach someone you trust',
            description: 'Consider asking someone to stay with you.',
            icon: Icons.people_outline_rounded,
            destination: KPage.kasama,
          ),
        ];

      case 'sad':
        return [
          const WellnessRecommendation(
            title: 'Give yourself a gentle moment',
            description: 'Try a calming activity at your own pace.',
            icon: Icons.spa_rounded,
            destination: KPage.sandali,
          ),
          const WellnessRecommendation(
            title: 'Write what you feel',
            description: 'Express your thoughts in your private journal.',
            icon: Icons.book_outlined,
            destination: KPage.thoughtJournal,
          ),
          const WellnessRecommendation(
            title: 'Connect with someone',
            description: 'Consider reaching out to a trusted person.',
            icon: Icons.favorite_outline_rounded,
            destination: KPage.kasama,
          ),
        ];

      case 'angry':
        return [
          const WellnessRecommendation(
            title: 'Pause and breathe',
            description: 'Give yourself time before responding.',
            icon: Icons.air_rounded,
            destination: KPage.sandali,
          ),
          const WellnessRecommendation(
            title: 'Put your thoughts into words',
            description: 'Write about what happened and what you need.',
            icon: Icons.edit_note_rounded,
            destination: KPage.thoughtJournal,
          ),
          const WellnessRecommendation(
            title: 'Take a moment to reflect',
            description: 'Explore your thoughts without rushing.',
            icon: Icons.lightbulb_outline_rounded,
            destination: KPage.linawin,
          ),
        ];

      case 'overwhelmed':
        return [
          const WellnessRecommendation(
            title: 'Ground yourself',
            description: 'Focus on your surroundings, one moment at a time.',
            icon: Icons.spa_rounded,
            destination: KPage.sandali,
          ),
          const WellnessRecommendation(
            title: 'Break things into smaller steps',
            description: 'Write down what needs attention.',
            icon: Icons.checklist_rounded,
            destination: KPage.linawin,
          ),
          const WellnessRecommendation(
            title: 'Ask for support',
            description: 'Consider talking with someone you trust.',
            icon: Icons.people_outline_rounded,
            destination: KPage.kasama,
          ),
        ];

      case 'tired':
        return [
          const WellnessRecommendation(
            title: 'Take a quiet break',
            description: 'Give yourself permission to pause and rest.',
            icon: Icons.bedtime_outlined,
            destination: KPage.sandali,
          ),
          const WellnessRecommendation(
            title: 'Check in with yourself',
            description: 'Reflect on what your body and mind might need.',
            icon: Icons.book_outlined,
            destination: KPage.thoughtJournal,
          ),
        ];

      case 'happy':
      case 'grateful':
        return [
          const WellnessRecommendation(
            title: 'Capture this moment',
            description: 'Write down something that made you feel good.',
            icon: Icons.favorite_outline_rounded,
            destination: KPage.thoughtJournal,
          ),
          const WellnessRecommendation(
            title: 'Practice mindfulness',
            description: 'Enjoy a moment of calm and appreciate the present.',
            icon: Icons.spa_rounded,
            destination: KPage.sandali,
          ),
        ];

      case 'calm':
        return [
          const WellnessRecommendation(
            title: 'Maintain your calm',
            description: 'Continue with a gentle mindfulness activity.',
            icon: Icons.spa_rounded,
            destination: KPage.sandali,
          ),
          const WellnessRecommendation(
            title: 'Reflect on your day',
            description: 'Record something you want to remember.',
            icon: Icons.book_outlined,
            destination: KPage.thoughtJournal,
          ),
        ];

      case 'okay':
      default:
        return [
          const WellnessRecommendation(
            title: 'Check in with yourself',
            description: 'Take a moment to notice how you are feeling.',
            icon: Icons.self_improvement_rounded,
            destination: KPage.sandali,
          ),
          const WellnessRecommendation(
            title: 'Explore your thoughts',
            description: 'Write a short reflection about your day.',
            icon: Icons.edit_note_rounded,
            destination: KPage.thoughtJournal,
          ),
        ];
    }
  }

  static bool _isPositive(String mood) {
    final m = mood.toLowerCase();
    return m == 'happy' || m == 'grateful' || m == 'calm';
  }

  static String intensityMessage(int intensity, {String mood = ''}) {

    if (_isPositive(mood)) {
      if (intensity >= 4) {
        return 'It’s lovely to feel this way. Take a moment to enjoy it.';
      }

      return 'A gentle moment can help this good feeling last.';
    }

    if (intensity >= 4) {
      return 'This feeling seems quite intense. Be gentle with yourself '
          'and consider reaching out to someone you trust.';
    }

    if (intensity <= 2) {
      return 'A few gentle activities may help you maintain your well-being.';
    }

    return 'Here are some activities you can explore at your own pace.';
  }
}
