class OrbMessageService {
  OrbMessageService._();

  static String forHome({
    required DateTime now,
    String? latestMood,
    bool checkedInToday = false,
  }) {
    if (checkedInToday && latestMood != null) {
      switch (latestMood.toLowerCase()) {
        case 'anxious':
          return 'Feeling anxious is hard. Want to slow down together?';
        case 'sad':
          return 'I’m here with you. Want to talk about it?';
        case 'angry':
          return 'That sounds heavy. A short pause might help.';
        case 'overwhelmed':
          return 'One thing at a time. I can help you sort it out.';
        case 'tired':
          return 'You sound tired. Be gentle with yourself today.';
        case 'happy':
        case 'grateful':
          return 'So glad you’re feeling good. Hold on to it.';
        case 'calm':
          return 'Nice to hear you’re calm. Let’s keep that going.';
        default:
          return 'Thanks for checking in. I’m here if you need me.';
      }
    }

    final hour = now.hour;

    if (hour >= 5 && hour < 12) {
      return 'Good morning. How are you feeling today?';
    }

    if (hour >= 12 && hour < 18) {
      return 'Good afternoon. How are you feeling right now?';
    }

    return 'Good evening. How did today feel?';
  }
}
