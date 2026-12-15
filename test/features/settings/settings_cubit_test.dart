import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/settings/settings_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  SettingsCubit create([SharedPreferencesAsync? storage]) {
    final cubit = SettingsCubit(storage: storage);
    addTearDown(cubit.close);
    return cubit;
  }

  test(
    'preferences and progress survive a restart and a preferences reset',
    () async {
      final storage = _Preferences();
      final cubit = create(storage);
      final changes = cubit.state.copyWith(
        themeMode: ThemeMode.light,
        speed: 1.5,
        sensitivity: 0.75,
        sound: false,
        haptics: false,
        directDrag: false,
        manualControls: false,
      );
      const best = Duration(seconds: 15, milliseconds: 122);
      await cubit.recordMove();
      await cubit.recordSolve(const Duration(seconds: 20));
      await cubit.recordSolve(best);
      await cubit.recordSolve(const Duration(seconds: 16));
      await cubit.update(changes);

      final restored = create(storage);
      await restored.load();
      final settings = restored.state;
      expect(settings.themeMode, ThemeMode.light);
      expect(settings.speed, 1.5);
      expect(settings.sensitivity, 0.75);
      expect(settings.sound, isFalse);
      expect(settings.haptics, isFalse);
      expect(settings.directDrag, isFalse);
      expect(settings.manualControls, isFalse);
      expect(settings.totalMoves, 1);
      expect(settings.totalSolves, 3);
      expect(settings.bestTime, best);

      await restored.reset();
      final reset = create(storage);
      await reset.load();
      expect(reset.state.themeMode, ThemeMode.dark);
      expect(reset.state.speed, 1);
      expect(reset.state.sensitivity, 1);
      expect(reset.state.sound, isTrue);
      expect(reset.state.haptics, isTrue);
      expect(reset.state.directDrag, isTrue);
      expect(reset.state.manualControls, isTrue);
      expect(reset.state.totalMoves, 1);
      expect(reset.state.totalSolves, 3);
      expect(reset.state.bestTime, best);
    },
  );

  test('changes apply immediately while storage writes run in order', () async {
    final gate = Completer<void>();
    final storage = _Preferences(firstWrite: gate.future);
    final cubit = create(storage);
    final pending = [
      cubit.recordMove(),
      cubit.recordMove(),
      cubit.recordMove(),
    ];
    expect(cubit.state.totalMoves, 3);
    await Future<void>.delayed(Duration.zero);
    expect(storage.writes, hasLength(1));
    gate.complete();
    await Future.wait(pending);
    final restored = create(storage);
    await restored.load();
    expect(restored.state.totalMoves, 3);
  });

  test(
    'invalid persisted values fall back without dropping valid ones',
    () async {
      final storage = _Preferences();
      final cubit = create(storage);
      await cubit.recordMove();
      final key = storage.values.keys.single;
      storage.values[key] = '{';
      final restored = create(storage);
      await restored.load();
      expect(restored.state.totalMoves, 0);
      storage.values[key] = jsonEncode({
        'themeMode': 'invalid',
        'speed': -1,
        'sensitivity': 5,
        'sound': 'yes',
        'manualControls': false,
        'totalMoves': -2,
        'totalSolves': 2.5,
        'bestTimeUs': -3,
      });
      await restored.load();
      expect(restored.state.themeMode, ThemeMode.dark);
      expect(restored.state.speed, 0.5);
      expect(restored.state.sensitivity, 2);
      expect(restored.state.sound, isTrue);
      expect(restored.state.manualControls, isFalse);
      expect(restored.state.totalMoves, 0);
      expect(restored.state.totalSolves, 0);
      expect(restored.state.bestTime, isNull);
    },
  );

  test(
    'a plugin failure keeps in-memory changes and later writes recover',
    () async {
      final storage = _Preferences(failFirst: true);
      final cubit = create(storage);
      await cubit.load();
      await cubit.recordMove();
      expect(cubit.state.totalMoves, 1);
      await cubit.recordMove();
      final restored = create(storage);
      await restored.load();
      expect(restored.state.totalMoves, 2);
    },
  );

  test(
    'memory mode rejects invalid time and normalizes non-finite settings',
    () async {
      final cubit = create();
      await cubit.load();
      await cubit.recordSolve(Duration.zero);
      await cubit.recordSolve(const Duration(seconds: -1));
      await cubit.update(
        const StudioSettings(speed: double.nan, sensitivity: double.infinity),
      );
      expect(cubit.state.totalSolves, 0);
      expect(cubit.state.bestTime, isNull);
      expect(cubit.state.speed, 1);
      expect(cubit.state.sensitivity, 1);
    },
  );
}

class _Preferences extends Fake implements SharedPreferencesAsync {
  _Preferences({this.firstWrite, this.failFirst = false});

  final Future<void>? firstWrite;
  final bool failFirst;
  final values = <String, String>{};
  final writes = <String>[];

  @override
  Future<String?> getString(String key) async {
    if (failFirst && writes.isEmpty) throw StateError('Unavailable');
    return values[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    writes.add(value);
    if (writes.length == 1) {
      if (failFirst) throw StateError('Unavailable');
      await firstWrite;
    }
    values[key] = value;
  }
}
