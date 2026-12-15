import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
final class StudioSettings {
  const StudioSettings({
    this.themeMode = ThemeMode.dark,
    this.sensitivity = 1,
    this.speed = 1,
    this.directDrag = true,
    this.manualControls = true,
    this.sound = true,
    this.haptics = true,
    this.totalMoves = 0,
    this.totalSolves = 0,
    this.bestTime,
  });

  final ThemeMode themeMode;
  final double sensitivity;
  final double speed;
  final bool directDrag;
  final bool manualControls;
  final bool sound;
  final bool haptics;
  final int totalMoves;
  final int totalSolves;
  final Duration? bestTime;

  StudioSettings copyWith({
    ThemeMode? themeMode,
    double? sensitivity,
    double? speed,
    bool? directDrag,
    bool? manualControls,
    bool? sound,
    bool? haptics,
    int? totalMoves,
    int? totalSolves,
    Duration? bestTime,
  }) => StudioSettings(
    themeMode: themeMode ?? this.themeMode,
    sensitivity: _scale(sensitivity ?? this.sensitivity),
    speed: _scale(speed ?? this.speed),
    directDrag: directDrag ?? this.directDrag,
    manualControls: manualControls ?? this.manualControls,
    sound: sound ?? this.sound,
    haptics: haptics ?? this.haptics,
    totalMoves: totalMoves ?? this.totalMoves,
    totalSolves: totalSolves ?? this.totalSolves,
    bestTime: bestTime ?? this.bestTime,
  );

  static double _scale(Object? value) =>
      value is num && value.isFinite ? value.toDouble().clamp(0.5, 2.0) : 1.0;

  factory StudioSettings._fromJson(Map<String, dynamic> data) {
    bool enabled(String name) => data[name] is! bool || data[name] == true;
    int count(String name) {
      final value = data[name];
      return value is int && value >= 0 && value < 9007199254740991 ? value : 0;
    }

    final solves = count('totalSolves');
    final micros = count('bestTimeUs');
    return StudioSettings(
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == data['themeMode'],
        orElse: () => ThemeMode.dark,
      ),
      sensitivity: _scale(data['sensitivity']),
      speed: _scale(data['speed']),
      directDrag: enabled('directDrag'),
      manualControls: enabled('manualControls'),
      sound: enabled('sound'),
      haptics: enabled('haptics'),
      totalMoves: count('totalMoves'),
      totalSolves: solves,
      bestTime: solves > 0 && micros > 0
          ? Duration(microseconds: micros)
          : null,
    );
  }

  Map<String, Object?> _toJson() => {
    'themeMode': themeMode.name,
    'sensitivity': sensitivity,
    'speed': speed,
    'directDrag': directDrag,
    'manualControls': manualControls,
    'sound': sound,
    'haptics': haptics,
    'totalMoves': totalMoves,
    'totalSolves': totalSolves,
    'bestTimeUs': bestTime?.inMicroseconds,
  };
}

final class SettingsCubit extends Cubit<StudioSettings> {
  SettingsCubit({this._storage}) : super(const StudioSettings());

  static const _key = 'studio.settings.v1';
  final SharedPreferencesAsync? _storage;
  Future<void> _writes = Future.value();

  Future<void> load() async {
    final storage = _storage;
    if (storage == null || isClosed) return;
    final initial = state;
    try {
      await _writes;
      final saved = await storage.getString(_key);
      if (saved == null || isClosed || !identical(initial, state)) return;
      final data = jsonDecode(saved);
      if (data is Map<String, dynamic>) emit(StudioSettings._fromJson(data));
    } catch (error) {
      debugPrint('Could not load studio settings: $error');
    }
  }

  Future<void> update(StudioSettings value) => _save(
    state.copyWith(
      themeMode: value.themeMode,
      sensitivity: value.sensitivity,
      speed: value.speed,
      directDrag: value.directDrag,
      manualControls: value.manualControls,
      sound: value.sound,
      haptics: value.haptics,
    ),
  );

  Future<void> reset() => update(const StudioSettings());

  Future<void> recordMove() =>
      _save(state.copyWith(totalMoves: state.totalMoves + 1));

  Future<void> recordSolve(Duration elapsed) {
    if (elapsed <= Duration.zero) return _writes;
    final best = state.bestTime;
    return _save(
      state.copyWith(
        totalSolves: state.totalSolves + 1,
        bestTime: best == null || elapsed < best ? elapsed : best,
      ),
    );
  }

  Future<void> _save(StudioSettings value) {
    if (isClosed) return _writes;
    emit(value);
    final storage = _storage;
    if (storage == null) return _writes;
    return _writes = _writes.then((_) async {
      try {
        await storage.setString(_key, jsonEncode(value._toJson()));
      } catch (error) {
        debugPrint('Could not save studio settings: $error');
      }
    });
  }

  @override
  Future<void> close() async {
    await super.close();
    if (_storage != null) await _writes;
  }
}
