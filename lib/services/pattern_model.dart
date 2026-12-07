import 'dart:math' as math;

/// On-device "experience patterns" model.
///
/// Trained in `analysis/02_patterns_model.ipynb` on the DASS-42 dataset:
/// K-means found 4 patterns, then a multinomial logistic regression learned to
/// recognise the pattern from 10 cards. This file only does the arithmetic the
/// notebook exported: score = intercept + sum(weight x tapped), then softmax.
/// It has no Flutter or Firebase imports so it can be unit-tested directly
/// against the Python results (test/pattern_model_test.dart).
///
/// Describes common patterns of experiences. Not a diagnosis.

class PatternCard {
  final String id;
  final String label;
  final String scale;

  const PatternCard({required this.id, required this.label, this.scale = ''});
}

class PatternSuggestion {
  final String message;
  final List<String> tools;

  const PatternSuggestion({required this.message, required this.tools});
}

class PatternResult {
  /// Most likely pattern.
  final String pattern;

  /// Probability of each pattern, sorted from most to least likely.
  final List<({String pattern, double p})> ranked;

  /// True when the top probability reaches the model's confidence threshold.
  final bool confident;

  final double heaviness;

  const PatternResult({
    required this.pattern,
    required this.ranked,
    required this.confident,
    required this.heaviness,
  });

  double get confidence => ranked.first.p;

  /// Second most likely pattern, used for "somewhere between ..." when not confident.
  String get runnerUp => ranked.length > 1 ? ranked[1].pattern : pattern;
}

enum PatternTrend { lighter, steady, heavier }

class PatternModel {
  final int version;
  final List<PatternCard> cards;
  final List<PatternCard> safetyCards;
  final List<String> patterns;
  final List<double> intercepts;
  final List<List<double>> weights; // [pattern][card]
  final double threshold;
  final Map<String, double> heaviness;
  final Map<String, double> shareYoungAsean;
  final Map<String, int> oneInYoungAsean;
  final Map<String, PatternSuggestion> suggestions;

  const PatternModel({
    required this.version,
    required this.cards,
    required this.safetyCards,
    required this.patterns,
    required this.intercepts,
    required this.weights,
    required this.threshold,
    required this.heaviness,
    required this.shareYoungAsean,
    required this.oneInYoungAsean,
    required this.suggestions,
  });

  factory PatternModel.fromJson(Map<String, dynamic> j) {
    List<PatternCard> cardList(Object? raw) => [
          for (final c in (raw as List? ?? const []))
            PatternCard(
              id: c['id'] as String,
              label: c['label'] as String,
              scale: (c['scale'] ?? '') as String,
            ),
        ];

    Map<String, double> doubles(Object? raw) => {
          for (final e in (raw as Map? ?? const {}).entries)
            e.key as String: (e.value as num).toDouble(),
        };

    final model = PatternModel(
      version: (j['version'] as num?)?.toInt() ?? 1,
      cards: cardList(j['cards']),
      safetyCards: cardList(j['safety_cards']),
      patterns: [for (final p in j['patterns'] as List) p as String],
      intercepts: [
        for (final v in j['intercepts'] as List) (v as num).toDouble(),
      ],
      weights: [
        for (final row in j['weights'] as List)
          [for (final v in row as List) (v as num).toDouble()],
      ],
      threshold: (j['confidence_threshold'] as num).toDouble(),
      heaviness: doubles(j['heaviness']),
      shareYoungAsean: doubles(j['share_young_asean']),
      oneInYoungAsean: {
        for (final e in (j['one_in_young_asean'] as Map? ?? const {}).entries)
          e.key as String: (e.value as num).toInt(),
      },
      suggestions: {
        for (final e in (j['suggestions'] as Map? ?? const {}).entries)
          e.key as String: PatternSuggestion(
            message: (e.value['message'] ?? '') as String,
            tools: [for (final t in e.value['tools'] as List) t as String],
          ),
      },
    );

    if (model.weights.length != model.patterns.length ||
        model.intercepts.length != model.patterns.length ||
        model.weights.any((row) => row.length != model.cards.length)) {
      throw const FormatException('Pattern model shapes do not match.');
    }
    return model;
  }

  /// Probabilities for each pattern, in [patterns] order.
  /// [taps] has one 0/1 entry per card, in [cards] order.
  List<double> probabilities(List<int> taps) {
    if (taps.length != cards.length) {
      throw ArgumentError('Expected ${cards.length} taps, got ${taps.length}.');
    }

    final scores = <double>[
      for (var k = 0; k < patterns.length; k++)
        intercepts[k] +
            [for (var i = 0; i < taps.length; i++) weights[k][i] * taps[i]]
                .fold(0.0, (a, b) => a + b),
    ];

    // Softmax, shifted by the max score for numerical stability.
    final top = scores.reduce(math.max);
    final exps = [for (final s in scores) math.exp(s - top)];
    final total = exps.reduce((a, b) => a + b);
    return [for (final e in exps) e / total];
  }

  /// Runs the model on the set of tapped card ids.
  PatternResult predict(Set<String> tappedIds) {
    final taps = [for (final c in cards) tappedIds.contains(c.id) ? 1 : 0];
    final probs = probabilities(taps);

    final ranked = [
      for (var k = 0; k < patterns.length; k++)
        (pattern: patterns[k], p: probs[k]),
    ]..sort((a, b) => b.p.compareTo(a.p));

    return PatternResult(
      pattern: ranked.first.pattern,
      ranked: ranked,
      confident: ranked.first.p >= threshold,
      heaviness: heaviness[ranked.first.pattern] ?? 0,
    );
  }

  /// IF-THEN safety rule: any safety card skips the model entirely.
  bool isSafetyTap(Set<String> tappedIds) =>
      safetyCards.any((c) => tappedIds.contains(c.id));

  /// IF-THEN trend rule. [heavinessNewestFirst] holds the heaviness of each
  /// saved pattern check-in, newest first. Compares the average of the most
  /// recent check-ins (up to 3) with the same number just before them.
  /// Returns null when there are fewer than 2 check-ins to compare.
  static PatternTrend? trend(List<double> heavinessNewestFirst,
      {double margin = 0.1}) {
    final n = math.min(3, heavinessNewestFirst.length ~/ 2);
    if (n == 0) return null;

    double avg(Iterable<double> xs) => xs.reduce((a, b) => a + b) / xs.length;
    final recent = avg(heavinessNewestFirst.take(n));
    final before = avg(heavinessNewestFirst.skip(n).take(n));

    if (recent > before + margin) return PatternTrend.heavier;
    if (recent < before - margin) return PatternTrend.lighter;
    return PatternTrend.steady;
  }
}
