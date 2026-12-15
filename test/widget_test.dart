import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_scene/scene.dart' as scene;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:rubik_resolve_easy/app/app.dart';
import 'package:rubik_resolve_easy/app/di/injection.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/cube_3d_renderer.dart';

void main() {
  tearDown(() async => GetIt.instance.reset());

  testWidgets(
    'Android starts with an interactive cube on the current test backend',
    (tester) async {
      final hostUsesImpeller = ui.ImageFilter.isShaderFilterSupported;
      if (hostUsesImpeller) {
        await tester.runAsync(scene.Scene.initializeStaticResources);
      }
      configureDependencies();
      await tester.pumpWidget(const RubikApp());
      await tester.pumpAndSettle();
      await _play(tester);
      await tester.pumpAndSettle();

      final viewport = find.byKey(const ValueKey('cube_scene_paint'));
      expect(viewport, findsOneWidget);
      final cubit = BlocProvider.of<SimulatorCubit>(tester.element(viewport));
      expect(
        cubit.renderer,
        hostUsesImpeller ? isA<Cube3DRenderer>() : isA<CanvasCubeRenderer>(),
      );
      await tester.tap(find.byKey(const ValueKey('manual_toggle')));
      await tester.pumpAndSettle();
      final turn = find.byKey(const ValueKey('selected_move_F'));
      await tester.ensureVisible(turn);
      await tester.tap(turn);
      await tester.pumpAndSettle();
      expect(cubit.state.cubeState.isSolved, isFalse);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(844, 390), 1.0),
    (const Size(320, 568), 1.3),
    (const Size(640, 360), 1.3),
    (const Size(1200, 800), 1.3),
  ]) {
    testWidgets('Studio fits $size at text scale $textScale', (tester) async {
      final pending = Completer<Cube3DRenderer>();
      GetIt.instance.registerFactory<SimulatorCubit>(
        () => SimulatorCubit(() => pending.future),
      );
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      configureDependencies();
      await tester.pumpWidget(const RubikApp());
      expect(find.text('Rubik Studio'), findsOneWidget);
      await _play(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Preparing your cube'), findsOneWidget);
      expect(find.byTooltip('Reset camera'), findsOneWidget);
      expect(find.byTooltip('Zoom in'), findsOneWidget);
      expect(find.byTooltip('Zoom out'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      pending.completeError(StateError('Screen was closed'));
      await tester.pump();
    });
  }

  testWidgets('Failed initialization offers a working retry', (tester) async {
    var attempts = 0;
    GetIt.instance.registerFactory<SimulatorCubit>(
      () => SimulatorCubit(() async {
        attempts++;
        throw StateError('Unavailable GPU');
      }),
    );
    configureDependencies();
    await tester.pumpWidget(const RubikApp());
    await _play(tester);
    await tester.pumpAndSettle();
    expect(find.text('The studio could not open'), findsOneWidget);
    expect(find.textContaining('Unavailable GPU'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _play(WidgetTester tester) async {
  final play = find.byKey(const ValueKey('play_now'));
  await tester.ensureVisible(play);
  await tester.pumpAndSettle();
  await tester.tap(play);
}
