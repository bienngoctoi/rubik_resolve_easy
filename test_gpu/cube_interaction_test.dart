import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:rubik_resolve_easy/app/app.dart';
import 'package:rubik_resolve_easy/app/di/injection.dart';
import 'package:rubik_resolve_easy/features/learning/presentation/cubit/course_cubit.dart';
import 'package:rubik_resolve_easy/features/learning/presentation/cubit/learning_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/orbit_camera_controller.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/cube_3d_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/widgets/cube_viewport.dart';
import 'package:vector_math/vector_math.dart' as vm;

// Requires --enable-impeller --enable-flutter-gpu. This exercises the real
// renderer and never substitutes a screenshot or a fake scene for the cube.
void main() {
  testWidgets(
    'cube supports touch, wheel, camera controls and responsive lifecycle',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      // Flutter tests normally substitute the block-shaped Ahem font. Load
      // the SDK's own Material fonts for reviewable screenshots, without
      // adding a production font dependency or machine-specific file paths.
      await tester.runAsync(_loadPreviewFonts);

      await GetIt.instance.reset();
      addTearDown(() => GetIt.instance.reset());
      final renderer = (await tester.runAsync(Cube3DRenderer.create))!;
      addTearDown(renderer.dispose);
      GetIt.instance.registerFactory<SimulatorCubit>(
        () => SimulatorCubit(() async => renderer),
      );
      configureDependencies();
      final captureKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: captureKey, child: const RubikApp()),
      );
      await tester.pumpAndSettle();
      await _capture(tester, captureKey, 'studio_home.png');
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await _capture(tester, captureKey, 'studio_settings.png');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('play_now')));
      await tester.pumpAndSettle();

      expect(find.text('The studio could not open'), findsNothing);
      expect(find.byType(CubeViewport), findsOneWidget);
      final viewport = tester.widget<CubeViewport>(find.byType(CubeViewport));
      final camera = viewport.controller.camera;
      expect(renderer.cubieNodes, hasLength(26));
      expect(tester.takeException(), isNull);

      await _capture(tester, captureKey, 'studio_portrait.png');

      final animation = tester
          .element(find.byType(CubeViewport))
          .read<SimulatorCubit>()
          .animation!;
      final solved = animation.cubeState;
      final bounds = tester.getRect(find.byType(CubeViewport));
      final view = renderer
          .cameraFor(bounds.size, camera)
          .getViewTransform(bounds.size);
      Offset project(vm.Vector3 point) {
        final clip = view.perspectiveTransform(point);
        return bounds.center +
            Offset(clip.x * bounds.width, -clip.y * bounds.height) / 2;
      }

      final start = project(vm.Vector3(0, 1, renderer.stickerSurface));
      final direction =
          project(vm.Vector3(-1, 1, renderer.stickerSurface)) - start;
      final finger = await tester.startGesture(start);
      await tester.pump();
      await _capture(tester, captureKey, 'sticker_selected.png');
      await finger.moveBy(direction * (72 / direction.distance));
      await tester.pump();
      expect(animation.isGesturing, isTrue);
      expect(animation.cubeState, same(solved));
      expect(renderer.matches(solved), isFalse);
      expect(find.byKey(const ValueKey('turn_feedback')), findsOneWidget);
      await _capture(tester, captureKey, 'direct_turn.png');
      await finger.up();
      await tester.pumpAndSettle();
      final move = CubeMove(CubeFace.up);
      expect(animation.history, [move]);
      expect(animation.cubeState, const CubeEngine().apply(solved, move));
      expect(renderer.matches(animation.cubeState), isTrue);
      _expectDefaultPose(camera);
      animation.undo();
      await tester.pumpAndSettle();
      expect(renderer.matches(solved), isTrue);
      await tester.tap(find.byKey(const ValueKey('manual_toggle')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('mode_orbit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mode_orbit')));
      await tester.pumpAndSettle();
      final beforeDrag = camera.yaw;
      await tester.dragFrom(
        tester.getCenter(find.byType(CubeViewport)),
        const Offset(-110, 45),
      );
      await tester.pumpAndSettle();
      expect((camera.yaw - beforeDrag).abs(), greaterThan(0.1));
      expect(animation.history, isEmpty);
      await tester.tap(find.byKey(const ValueKey('mode_auto')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('manual_toggle')));
      await tester.pumpAndSettle();

      final beforeZoom = camera.targetDistance;
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
      expect(camera.targetDistance, lessThan(beforeZoom));
      final zoomedIn = camera.targetDistance;
      await tester.tap(find.byTooltip('Zoom out'));
      await tester.pumpAndSettle();
      expect(camera.targetDistance, greaterThan(zoomedIn));

      await tester.tap(find.text('Reset view'));
      await tester.pumpAndSettle();
      _expectDefaultPose(camera);

      // Move both touch pointers repeatedly so the scale recognizer crosses
      // its threshold before comparing the resulting zoom intent.
      final center = tester.getCenter(find.byType(CubeViewport));
      final beforePinch = camera.targetDistance;
      final left = await tester.startGesture(
        center - const Offset(45, 0),
        pointer: 1,
      );
      final right = await tester.startGesture(
        center + const Offset(45, 0),
        pointer: 2,
      );
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await left.moveBy(const Offset(-10, 0));
        await right.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
      expect(camera.targetDistance, lessThan(beforePinch));

      final beforeWheel = camera.targetDistance;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: center,
          kind: PointerDeviceKind.mouse,
          scrollDelta: const Offset(0, 150),
        ),
      );
      await tester.pumpAndSettle();
      expect(camera.targetDistance, greaterThan(beforeWheel));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final pausedYaw = camera.yaw;
      viewport.controller.orbitBy(0.4, -0.2);
      await tester.pump(const Duration(milliseconds: 500));
      expect(camera.yaw, pausedYaw);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect((camera.yaw - pausedYaw).abs(), greaterThan(0.1));

      viewport.controller.resetCamera();
      await tester.pumpAndSettle();
      _expectDefaultPose(camera);
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(find.byType(CubeViewport), findsOneWidget);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Landscape must not overflow.',
      );
      await _capture(tester, captureKey, 'studio_landscape.png');
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      animation.scramble(random: math.Random(5));
      await tester.pumpAndSettle();
      expect(renderer.matches(animation.cubeState), isTrue);
      await _capture(tester, captureKey, 'studio_scramble.png');
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .element(find.byType(CubeViewport))
            .read<SimulatorCubit>()
            .renderer,
        same(renderer),
      );
      expect(renderer.matches(animation.cubeState), isTrue);
      await _capture(tester, captureKey, 'studio_light.png');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets('lesson demo and practice share a synchronized 3D cube', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.runAsync(_loadPreviewFonts);

    await GetIt.instance.reset();
    addTearDown(() => GetIt.instance.reset());
    final renderer = (await tester.runAsync(Cube3DRenderer.create))!;
    addTearDown(renderer.dispose);
    GetIt.instance.registerFactory<SimulatorCubit>(
      () => SimulatorCubit(() async => renderer),
      instanceName: 'learning',
    );
    configureDependencies();
    final course = GetIt.instance<CourseCubit>();
    final captureKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: captureKey, child: const RubikApp()),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder control) async {
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();
      await tester.tap(control);
    }

    await tap(find.text('Learn'));
    await tester.pumpAndSettle();
    expect(find.text('Learn Rubik'), findsOneWidget);
    await _capture(tester, captureKey, 'learning_home.png');
    await tap(find.byKey(const ValueKey('lesson_white-cross')));
    await tester.pumpAndSettle();
    final viewport = tester.element(find.byType(CubeViewport));
    final lesson = viewport.read<LearningCubit>();
    final simulator = viewport.read<SimulatorCubit>();
    final setup = lesson.state.step.setup;
    final expected = const CubeEngine().apply(
      setup,
      CubeMove(CubeFace.front, 2),
    );
    expect(lesson.state.demo, isFalse);
    expect(renderer.matches(setup), isTrue);
    await _capture(tester, captureKey, 'learning_practice.png');

    await tap(find.text('Demo'));
    await tester.pumpAndSettle();
    await tap(find.byTooltip('Play'));
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(lesson.state.playing, isTrue);
    expect(lesson.state.cubeState, setup);
    expect(renderer.matches(setup), isFalse);
    await _capture(tester, captureKey, 'learning_demo.png');
    await tester.pumpAndSettle();
    expect(lesson.state.finished, isTrue);
    expect(lesson.state.cubeState, expected);
    expect(renderer.matches(expected), isTrue);
    expect(course.state.fraction, 0);

    await tap(find.text('Practice'));
    await tester.pumpAndSettle();
    expect(simulator.renderer, same(renderer));
    expect(renderer.matches(setup), isTrue);
    await tap(find.byKey(const ValueKey('practice_F2')));
    await tester.pumpAndSettle();
    expect(lesson.state.complete, isTrue);
    expect(lesson.state.cubeState, expected);
    expect(renderer.matches(expected), isTrue);
    expect(course.state.stepIndex, 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Learn Rubik'), findsOneWidget);
    expect(simulator.isClosed, isTrue);
    expect(lesson.isClosed, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Learn'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _loadPreviewFonts() async {
  final config = File('.dart_tool/package_config.json');
  final json = jsonDecode(await config.readAsString()) as Map<String, dynamic>;
  final flutter = (json['packages'] as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .firstWhere((package) => package['name'] == 'flutter');
  final root = config.uri.resolve('${flutter['rootUri']}/');
  final fonts = root.resolve('../../bin/cache/artifacts/material_fonts/');
  final roboto = FontLoader('Roboto');
  for (final file in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]) {
    roboto.addFont(
      File.fromUri(
        fonts.resolve(file),
      ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

void _expectDefaultPose(OrbitCameraController camera) {
  expect(
    camera.distance,
    closeTo(OrbitCameraController.defaultDistance, 0.00001),
  );
  expect(camera.pitch, closeTo(OrbitCameraController.defaultPitch, 0.00001));
  expect(
    math.cos(camera.yaw),
    closeTo(math.cos(OrbitCameraController.defaultYaw), 0.00001),
  );
  expect(
    math.sin(camera.yaw),
    closeTo(math.sin(OrbitCameraController.defaultYaw), 0.00001),
  );
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String filename,
) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(png, isNotNull);
      final directory = Directory('build/phase1_preview');
      await directory.create(recursive: true);
      await File('${directory.path}/$filename').writeAsBytes(
        png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  });
}
