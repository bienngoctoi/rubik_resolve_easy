import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/learning_lesson.dart';
import '../domain/learning_progress.dart';

final class LearningProgressStorage {
  LearningProgressStorage(this._storage);

  static const _key = 'studio.learning.v1';
  final SharedPreferencesAsync? _storage;
  Future<void> _writes = Future.value();
  Future<void>? get pending => _storage == null ? null : _writes;

  Future<LearningProgress?> load(List<LearningLesson> course) async {
    try {
      await _writes;
      final raw = await _storage?.getString(_key);
      if (raw == null) return null;
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return null;
      final dates = data['completedAt'];
      if (dates is! Map<String, dynamic>) return null;
      final completed = <String, DateTime>{};
      for (final entry in dates.entries) {
        final rawDate = entry.value;
        if (rawDate is! String) continue;
        final date = DateTime.tryParse(rawDate);
        if (date != null && date.isUtc && date.toIso8601String() == rawDate) {
          completed[entry.key] = date;
        }
      }
      final id = data['currentLessonId'];
      final index = data['stepIndex'];
      return LearningProgress.restore(
        course,
        completedAt: completed,
        currentLessonId: id is String ? id : null,
        stepIndex: index is int ? index : 0,
      );
    } catch (error) {
      debugPrint('Could not load learning progress. $error');
      return null;
    }
  }

  Future<void> save(LearningProgress progress) {
    final storage = _storage;
    if (storage == null) return _writes;
    return _writes = _writes.then((_) async {
      try {
        await storage.setString(
          _key,
          jsonEncode({
            'completedAt': progress.completedAt.map(
              (id, date) => MapEntry(id, date.toIso8601String()),
            ),
            'currentLessonId': progress.currentLessonId,
            'stepIndex': progress.stepIndex,
          }),
        );
      } catch (error) {
        debugPrint('Could not save learning progress. $error');
      }
    });
  }
}
