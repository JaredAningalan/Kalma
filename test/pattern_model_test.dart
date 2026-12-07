import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalma/services/pattern_model.dart';

/// Checks that the Dart model gives the same answers as the Python model it
/// was exported from (cases generated in analysis/02_patterns_model.ipynb).
void main() {
  final model = PatternModel.fromJson(
    jsonDecode(
            File('assets/models/kalma_patterns_model.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final cases = jsonDecode(
    File('test/fixtures/kalma_patterns_parity_cases.json').readAsStringSync(),
  ) as List;

  group('Pattern model matches Python', () {
    test('loads 10 cards and 4 patterns', () {
      expect(model.cards, hasLength(10));
      expect(model.patterns, hasLength(4));
      expect(model.safetyCards.map((c) => c.id), containsAll(['Q21', 'Q38']));
    });

    test('all ${cases.length} parity cases match', () {
      for (final c in cases) {
        final taps = [for (final t in c['taps'] as List) (t as num).toInt()];
        final expected = [
          for (final p in c['expected_probabilities'] as List)
            (p as num).toDouble(),
        ];

        final probs = model.probabilities(taps);
        for (var k = 0; k < probs.length; k++) {
          expect(probs[k], closeTo(expected[k], 1e-4),
              reason: 'taps $taps, pattern ${model.patterns[k]}');
        }

        final tapped = {
          for (var i = 0; i < taps.length; i++)
            if (taps[i] == 1) model.cards[i].id,
        };
        expect(model.predict(tapped).pattern, c['expected_pattern']);
      }
    });
  });

  group('Rules', () {
    test('safety cards are caught before the model', () {
      expect(model.isSafetyTap({'Q21'}), isTrue);
      expect(model.isSafetyTap({'Q38', 'Q13'}), isTrue);
      expect(model.isSafetyTap({'Q13', 'Q28'}), isFalse);
    });

    test('no cards tapped means mostly okay, confidently', () {
      final r = model.predict({});
      expect(r.pattern, 'Mostly okay');
      expect(r.confident, isTrue);
    });

    test('trend compares recent check-ins with earlier ones', () {
      expect(PatternModel.trend([]), isNull);
      expect(PatternModel.trend([0.8]), isNull);
      expect(PatternModel.trend([0.1, 0.8]), PatternTrend.lighter);
      expect(PatternModel.trend([0.8, 0.8, 0.1, 0.1]), PatternTrend.heavier);
      expect(PatternModel.trend([0.42, 0.50, 0.42, 0.50]), PatternTrend.steady);
    });
  });
}
