import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef MemoryTurn = ({bool me, String text});

class ChatMemory {
  final String summary;
  final List<MemoryTurn> recent;

  const ChatMemory({this.summary = '', this.recent = const []});

  bool get isEmpty => summary.trim().isEmpty && recent.isEmpty;

  Map<String, dynamic> toJson() => {
        'summary': summary,
        'recent': [
          for (final t in recent) {'me': t.me, 'text': t.text},
        ],
      };

  static ChatMemory fromJson(Object? raw) {
    if (raw is! Map) return const ChatMemory();

    final turns = <MemoryTurn>[];
    for (final t in (raw['recent'] as List? ?? const [])) {
      if (t is! Map) continue;
      final text = (t['text'] ?? '').toString();
      if (text.trim().isEmpty) continue;
      turns.add((me: t['me'] == true, text: text));
    }

    return ChatMemory(
      summary: (raw['summary'] ?? '').toString(),
      recent: turns,
    );
  }
}

class MemoryService {
  MemoryService._();
  static final MemoryService instance = MemoryService._();

  static const String enabledKey = 'kalma.memory.enabled';

  static const int maxRecent = 20;
  static const int compactBatch = 10;

  String get _key =>
      'kalma.memory.v1.${FirebaseAuth.instance.currentUser?.uid ?? 'guest'}';

  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(enabledKey) ?? false;
    } catch (e) {
      debugPrint('Memory flag read error: $e');
      return false;
    }
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, value);
    if (!value) await clear();
  }

  Future<ChatMemory> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(enabledKey) ?? false)) return const ChatMemory();

      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return const ChatMemory();

      return ChatMemory.fromJson(jsonDecode(raw));
    } catch (e) {
      debugPrint('Memory load error: $e');
      return const ChatMemory();
    }
  }

  Future<void> save(ChatMemory memory) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(enabledKey) ?? false)) return;
      await prefs.setString(_key, jsonEncode(memory.toJson()));
    } catch (e) {
      debugPrint('Memory save error: $e');
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (e) {
      debugPrint('Memory clear error: $e');
    }
  }
}
