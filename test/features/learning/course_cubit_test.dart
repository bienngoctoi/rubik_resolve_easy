import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/learning/data/beginner_course.dart';
import 'package:rubik_resolve_easy/features/learning/domain/learning_lesson.dart';
import 'package:rubik_resolve_easy/features/learning/presentation/cubit/course_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final first = beginnerCourse.first;
  final second = beginnerCourse[1];
  final third = beginnerCourse[2];

  CourseCubit create([SharedPreferencesAsync? storage]) {
    final cubit = CourseCubit(storage: storage);
    addTearDown(cubit.close);
    return cubit;
  }

  Future<void> finish(CourseCubit cubit, LearningLesson lesson) async {
    for (var index = 0; index < lesson.steps.length; index++) {
      await cubit.completeStep(lesson, index);
    }
  }

  test('only the current unfinished exercise advances the course', () async {
    final cubit = create();
    final initial = cubit.state;
    expect(initial.currentLessonId, first.id);
    expect(initial.fraction, 0);
    expect(beginnerCourse.where(initial.isUnlocked), [first]);
    await cubit.completeStep(second, 0);
    await cubit.completeStep(first, -1);
    await cubit.completeStep(first, 1);
    expect(cubit.state, same(initial));
    await cubit.completeStep(first, 0);
    final partial = cubit.state;
    expect(partial.fraction, greaterThan(0));
    expect(partial.stepIndex, 1);
    expect(partial.isUnlocked(second), isFalse);
    await cubit.completeStep(first, 0);
    expect(cubit.state, same(partial));
    await finish(cubit, first);
    expect(cubit.state.completedCount, 1);
    expect(cubit.state.isCompleted(first), isTrue);
    expect(cubit.state.currentLessonId, second.id);
    expect(cubit.state.stepIndex, 0);
    expect(beginnerCourse.where(cubit.state.isUnlocked), [first, second]);
    expect(initial.fraction, 0);
    expect(partial.completedAt, isEmpty);
  });

  test(
    'resume across restarts and replay without losing dates or steps',
    () async {
      final storage = _Preferences();
      final cubit = create(storage);
      await finish(cubit, first);
      await cubit.completeStep(second, 0);
      final restored = create(storage);
      await restored.load();
      final progress = restored.state;
      expect(progress.currentLessonId, second.id);
      expect(progress.stepIndex, 1);
      expect(progress.isUnlocked(third), isFalse);
      expect(progress.completedAt, cubit.state.completedAt);
      expect(progress.completedAt[first.id]!.isUtc, isTrue);
      expect(() => progress.completedAt.clear(), throwsUnsupportedError);
      final writes = storage.writes;
      await finish(restored, first);
      expect(restored.state, same(progress));
      expect(storage.writes, writes);
    },
  );

  test('a completed course and an explicit reset survive a restart', () async {
    final storage = _Preferences();
    final cubit = create(storage);
    for (final lesson in beginnerCourse) {
      await finish(cubit, lesson);
    }
    final restored = create(storage);
    await restored.load();
    expect(restored.state.completedCount, beginnerCourse.length);
    expect(restored.state.currentLessonId, isNull);
    expect(restored.state.fraction, 1);
    expect(restored.state.stepIndex, 0);
    expect(beginnerCourse.every(restored.state.isUnlocked), isTrue);
    await restored.reset();
    final fresh = create(storage);
    await fresh.load();
    expect(fresh.state.completedAt, isEmpty);
    expect(fresh.state.currentLessonId, first.id);
    expect(fresh.state.fraction, 0);
    expect(storage.values.keys.single, 'studio.learning.v1');
  });

  test(
    'corrupt storage cannot skip a prerequisite or step past a lesson',
    () async {
      final storage = _Preferences();
      const key = 'studio.learning.v1';
      storage.values[key] = '{';
      final cubit = create(storage);
      await cubit.load();
      expect(cubit.state.completedCount, 0);
      final date = DateTime.utc(2026, 1, 3).toIso8601String();
      for (final (lessonId, stepIndex) in [
        (third.id, 1),
        (second.id, -1),
        (second.id, second.steps.length),
      ]) {
        storage.values[key] = jsonEncode({
          'completedAt': {first.id: date, second.id: 'invalid', third.id: date},
          'currentLessonId': lessonId,
          'stepIndex': stepIndex,
        });
        final restored = create(storage);
        await restored.load();
        expect(restored.state.completedCount, 1);
        expect(restored.state.currentLessonId, second.id);
        expect(restored.state.stepIndex, 0);
        expect(restored.state.isUnlocked(third), isFalse);
      }
    },
  );

  test('rapid completion and reset write snapshots in order', () async {
    final gate = Completer<void>();
    final storage = _Preferences(firstWrite: gate.future);
    final cubit = create(storage);
    final writes = [
      cubit.completeStep(first, 0),
      cubit.completeStep(first, 1),
      cubit.reset(),
    ];
    expect(cubit.state.stepIndex, 0);
    await Future<void>.delayed(Duration.zero);
    expect(storage.writes, 1);
    gate.complete();
    await Future.wait(writes);
    expect(storage.writes, 3);
    final restored = create(storage);
    await restored.load();
    expect(restored.state.stepIndex, 0);
  });

  test(
    'memory survives a failed save and the next snapshot recovers',
    () async {
      final storage = _Preferences(failFirst: true);
      final cubit = create(storage);
      await cubit.completeStep(first, 0);
      expect(cubit.state.stepIndex, 1);
      await cubit.completeStep(first, 1);
      final restored = create(storage);
      await restored.load();
      expect(restored.state.fraction, cubit.state.fraction);
    },
  );
}

class _Preferences extends Fake implements SharedPreferencesAsync {
  _Preferences({this.firstWrite, this.failFirst = false});

  final Future<void>? firstWrite;
  final bool failFirst;
  final values = <String, String>{};
  final _writes = <String>[];
  int get writes => _writes.length;

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async {
    _writes.add(value);
    if (writes == 1) {
      if (failFirst) throw StateError('Storage unavailable');
      await firstWrite;
    }
    values[key] = value;
  }
}
