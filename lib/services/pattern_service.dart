import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_state.dart';
import 'pattern_model.dart';
import 'recommendation_service.dart';
import 'wellness_service.dart';

/// App-side glue for the experience patterns model: loads the bundled model,
/// maps its tool ids to Kalma pages, and summarises pattern history for the
/// history page and for Gemini (which only receives labels, never scores
/// anything itself).
class PatternService {
  PatternService._();
  static final PatternService instance = PatternService._();

  static const String assetPath = 'assets/models/kalma_patterns_model.json';

  PatternModel? _model;

  Future<PatternModel?> load() async {
    if (_model != null) return _model;
    try {
      final raw = await rootBundle.loadString(assetPath);
      _model = PatternModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Pattern model load error: $e');
    }
    return _model;
  }

  static const Map<String, WellnessRecommendation> _tools = {
    'breathing': WellnessRecommendation(
      title: 'Take a breathing break',
      description: 'Slow, comfortable breaths with the orb.',
      icon: Icons.air_rounded,
      destination: KPage.sandali,
    ),
    'grounding': WellnessRecommendation(
      title: 'Try 5-4-3-2-1 grounding',
      description: 'Notice what is around you, one sense at a time.',
      icon: Icons.spa_rounded,
      destination: KPage.sandali,
    ),
    'journal': WellnessRecommendation(
      title: 'Write it out',
      description: 'Put what you feel into your private journal.',
      icon: Icons.book_outlined,
      destination: KPage.thoughtJournal,
    ),
    'journal_gratitude': WellnessRecommendation(
      title: 'Capture something good',
      description: 'Write down one thing that went okay this week.',
      icon: Icons.favorite_outline_rounded,
      destination: KPage.thoughtJournal,
    ),
    'kasama': WellnessRecommendation(
      title: 'Reach someone you trust',
      description: "You don't have to carry this alone.",
      icon: Icons.people_outline_rounded,
      destination: KPage.kasama,
    ),
    'linawin': WellnessRecommendation(
      title: 'Sort your thoughts',
      description: "Untangle what's on your mind, one piece at a time.",
      icon: Icons.checklist_rounded,
      destination: KPage.linawin,
    ),
    'silent_mode': WellnessRecommendation(
      title: 'Take a quiet moment',
      description: 'Step away from the noise for a bit.',
      icon: Icons.bedtime_outlined,
      destination: KPage.silentMode,
    ),
  };

  static List<WellnessRecommendation> toolsFor(List<String> ids) => [
        for (final id in ids)
          if (_tools[id] != null) _tools[id]!
      ];

  static String trendLabel(PatternTrend? t) {
    switch (t) {
      case PatternTrend.lighter:
        return 'Getting lighter';
      case PatternTrend.heavier:
        return 'Getting heavier';
      case PatternTrend.steady:
        return 'About the same';
      case null:
        return 'Not enough check-ins yet';
    }
  }

  /// Saved pattern check-ins, newest first, from a list of mood documents.
  static List<Map<String, dynamic>> patternRecords(
      Iterable<Map<String, dynamic>> moodsNewestFirst) {
    return [
      for (final m in moodsNewestFirst)
        if (m['pattern'] is String && m['patternHeaviness'] is num) m,
    ];
  }

  static PatternTrend? trendOf(List<Map<String, dynamic>> patternRecords) =>
      PatternModel.trend([
        for (final r in patternRecords)
          (r['patternHeaviness'] as num).toDouble(),
      ]);

  /// Short, label-only context for Gemini. Returns null when there is no
  /// pattern history. Never includes the cards the person tapped.
  Future<String?> contextForAi() async {
    try {
      final moods = await WellnessService.instance.recentMoods(limit: 20);
      final records = patternRecords(moods);
      if (records.isEmpty) return null;

      final latest = records.first;
      final when = latest['createdAt'];
      var ago = '';
      if (when is Timestamp) {
        final days = DateTime.now().difference(when.toDate()).inDays;
        ago =
            days <= 0 ? ' (today)' : ' ($days day${days == 1 ? '' : 's'} ago)';
      }

      final pattern = latest['patternMix'] is String
          ? 'somewhere between ${latest['pattern']} and ${latest['patternMix']}'
          : latest['pattern'];

      return 'Latest weekly check-in pattern: $pattern$ago. '
          'Trend over recent check-ins: ${trendLabel(trendOf(records)).toLowerCase()}.';
    } catch (e) {
      debugPrint('Pattern context error: $e');
      return null;
    }
  }
}
