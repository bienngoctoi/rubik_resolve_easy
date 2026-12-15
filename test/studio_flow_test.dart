import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:rubik_resolve_easy/app/app.dart';
import 'package:rubik_resolve_easy/app/di/injection.dart';
import 'package:rubik_resolve_easy/features/home/home_page.dart';
import 'package:rubik_resolve_easy/features/settings/settings_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/cube_animation_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/widgets/cube_viewport.dart';

Finder keyed(String name) => find.byKey(ValueKey(name));

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> back(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

void main() {
  final services = GetIt.instance;
  late Duration now;
  late int created;
  late SettingsCubit preferences;
  final viewport = find.byType(CubeViewport);

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Rubik Studio',
      packageName: 'example',
      version: '4.2.0',
      buildNumber: '17',
      buildSignature: '',
    );
    now = Duration.zero;
    created = 0;
    services.registerFactory<SimulatorCubit>(() {
      created++;
      return SimulatorCubit(
        () async => CanvasCubeRenderer(),
        now: () => now,
        onUserMove: preferences.recordMove,
        onSolved: preferences.recordSolve,
      );
    });
    configureDependencies();
    preferences = services<SettingsCubit>();
  });
  tearDown(() => services.reset());

  Future<void> home(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const RubikApp());
    await tester.pumpAndSettle();
    expect(created, 0);
    expect(find.byType(ProgressCard), findsOneWidget);
  }

  Future<SimulatorCubit> play(WidgetTester tester) async {
    await tap(tester, keyed('play_now'));
    return tester.element(viewport).read<SimulatorCubit>();
  }

  testWidgets('learning, preview, settings and back keep the simulator lazy', (
    tester,
  ) async {
    await home(tester);
    await tap(tester, find.text('Learn'));
    expect(find.text('Learn Rubik'), findsOneWidget);
    expect(find.text('White Cross'), findsOneWidget);
    expect(find.text('Coming soon'), findsNothing);
    expect(viewport, findsNothing);
    await back(tester);
    await tap(tester, find.text('Scan & Solve'));
    expect(find.text('Coming soon'), findsOneWidget);
    expect(viewport, findsNothing);
    await back(tester);
    await tap(tester, find.byTooltip('Settings'));
    expect(find.text('Version 4.2.0 (17)'), findsOneWidget);
    await tap(tester, keyed('theme_light'));
    expect(
      Theme.of(tester.element(keyed('theme_light'))).brightness,
      Brightness.light,
    );
    await tap(tester, keyed('theme_system'));
    expect(preferences.state.themeMode, ThemeMode.system);
    await tap(tester, keyed('sound'));
    await tap(tester, keyed('haptics'));
    expect(preferences.state.sound, isFalse);
    expect(preferences.state.haptics, isFalse);
    await tap(tester, find.text('Reset preferences'));
    await tap(tester, find.text('Reset'));
    expect(preferences.state.sound, isTrue);
    expect(preferences.state.themeMode, ThemeMode.dark);
    await back(tester);
    expect(created, 0);
    await tap(tester, find.text('Scan & Solve'));
    await tap(tester, find.text('Open Simulator'));
    expect(viewport, findsOneWidget);
    await back(tester);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('manual moves, undo, redo and reset reflect committed history', (
    tester,
  ) async {
    await home(tester);
    final session = await play(tester);
    String value(String key) => tester.widget<Text>(keyed(key)).data!;
    expect(value('cube_status'), 'Solved');
    await tap(tester, keyed('manual_toggle'));
    await tap(tester, keyed('selected_move_F2'));
    await tap(tester, keyed("selected_move_F'"));
    expect(value('move_count'), '2');
    expect(value('notation_History'), "F2  F'");
    expect(value('cube_status'), 'Scrambled');
    await tap(tester, keyed('action_undo'));
    expect(value('move_count'), '1');
    expect(value('notation_History'), 'F2');
    await tap(tester, keyed('action_redo'));
    expect(value('move_count'), '2');
    await tap(tester, keyed('action_reset_cube'));
    expect(value('move_count'), '0');
    expect(value('cube_status'), 'Solved');
    await tap(tester, keyed('action_scramble'));
    expect(session.state.history, hasLength(20));
    expect(value('move_count'), '0');
    expect(value('notation_Scramble'), session.state.scrambleNotation);
    final scramble = keyed('notation_Scramble');
    final scrollable = Scrollable.of(tester.element(scramble));
    expect(scrollable.axisDirection, AxisDirection.right);
    expect(scrollable.position.pixels, 0);
    expect(value('cube_status'), 'Scrambled');
    await back(tester);
    expect(session.isClosed, isTrue);
    expect(session.renderer, isNull);
    expect(tester.widget<ProgressCard>(find.byType(ProgressCard)).moves, 2);
  });

  testWidgets(
    'a timed solve updates progress without rebuilding the painter on ticks',
    (tester) async {
      await home(tester);
      final session = await play(tester);
      final animation = session.animation!;
      session.scramble(length: 3, random: Random(7));
      await tester.pumpAndSettle();
      expect(find.text('First move starts the timer'), findsOneWidget);
      final solution = const CubeEngine().inverseSequence(
        session.state.history,
      );
      animation.enqueue(solution.first);
      await tester.pumpAndSettle();
      final before = tester.widget<CustomPaint>(keyed('cube_scene_paint'));
      now = const Duration(seconds: 5, milliseconds: 200);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.text('00:05.2'), findsOneWidget);
      expect(
        tester.widget<CustomPaint>(keyed('cube_scene_paint')),
        same(before),
      );
      animation.enqueueAll(solution.skip(1));
      await tester.pumpAndSettle();
      expect(session.state.isSolved, isTrue);
      expect(session.state.timerRunning, isFalse);
      expect(session.state.moveCount, 3);
      await back(tester);
      final progress = tester.widget<ProgressCard>(find.byType(ProgressCard));
      expect(progress.best, now);
      expect(progress.solves, 1);
      expect(progress.moves, 3);
      expect(progress.learningProgress, 0);
    },
  );

  testWidgets('settings change controls and keep the live cube and camera', (
    tester,
  ) async {
    await home(tester);
    final session = await play(tester);
    final renderer = session.renderer;
    final animation = session.animation!;
    animation.enqueue(CubeMove(CubeFace.down));
    await tester.pumpAndSettle();
    final pose = session.state.cubeState;
    final camera = tester.widget<CubeViewport>(viewport).controller.camera;
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, keyed('manual_controls'));
    await back(tester);
    expect(keyed('manual_toggle'), findsNothing);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, keyed('direct_drag'));
    await tap(tester, keyed('theme_light'));
    for (final key in ['Camera sensitivity', 'Animation speed']) {
      await tester.drag(keyed(key), const Offset(150, 0));
      await tester.pumpAndSettle();
    }
    await back(tester);
    expect(session.renderer, same(renderer));
    final notation = tester.widget<Text>(keyed('notation_History'));
    expect(
      notation.style!.color,
      Theme.of(tester.element(viewport)).colorScheme.onSurface,
    );
    expect(notation.style!.color!.computeLuminance(), lessThan(.12));
    expect(session.state.cubeState, same(pose));
    expect(
      tester.widget<CubeViewport>(viewport).controller.camera,
      same(camera),
    );
    expect(tester.widget<CubeViewport>(viewport).sensitivity, 2);
    expect(animation.quarterTurnDuration, const Duration(milliseconds: 120));
    expect(animation.mode, CubeInteractionMode.orbit);
    expect(keyed('manual_toggle'), findsOneWidget);
    await tester.drag(viewport, const Offset(110, 20));
    await tester.pumpAndSettle();
    expect(session.state.cubeState, same(pose));
    expect(created, 1);
    await back(tester);
    final fresh = await play(tester);
    expect(fresh.animation!.mode, CubeInteractionMode.orbit);
    expect(
      fresh.animation!.quarterTurnDuration,
      const Duration(milliseconds: 120),
    );
    expect(fresh.state.isSolved, isTrue);
    expect(created, 2);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.6),
    (const Size(360, 740), 2.0),
    (const Size(844, 390), 1.3),
    (const Size(768, 1024), 1.3),
    (const Size(1366, 768), 1.0),
  ]) {
    testWidgets('ready layout at $size with scale $scale', (tester) async {
      await home(tester, size: size, scale: scale);
      await tap(tester, find.byTooltip('Settings'));
      expect(tester.takeException(), isNull);
      await back(tester);
      final session = await play(tester);
      expect(tester.getSize(viewport).shortestSide, greaterThan(80));
      await tap(tester, keyed('manual_toggle'));
      await tap(tester, keyed('selected_move_F'));
      expect(session.state.moveCount, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'system feedback follows preferences only on player turns',
    (tester) async {
      await services.reset();
      configureDependencies();
      final settings = services<SettingsCubit>();
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      final session = services<SimulatorCubit>();
      await session.initialize();
      final animation = session.animation!;
      session.scramble(length: 2);
      animation.advance(4);
      expect(calls, isEmpty);
      final move = CubeMove(CubeFace.left);
      animation.enqueue(move);
      animation.advance(2);
      expect(calls, ['SystemSound.play', 'HapticFeedback.vibrate']);
      calls.clear();
      await settings.update(
        settings.state.copyWith(sound: false, haptics: false),
      );
      animation.enqueue(move);
      animation.advance(2);
      expect(calls, isEmpty);
      expect(settings.state.totalMoves, 2);
      await session.close();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
