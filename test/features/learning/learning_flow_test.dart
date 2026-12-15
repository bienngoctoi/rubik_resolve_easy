import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:rubik_resolve_easy/app/app.dart';
import 'package:rubik_resolve_easy/app/di/injection.dart';
import 'package:rubik_resolve_easy/features/learning/data/beginner_course.dart';
import 'package:rubik_resolve_easy/features/learning/presentation/cubit/course_cubit.dart';
import 'package:rubik_resolve_easy/features/learning/presentation/cubit/learning_cubit.dart';
import 'package:rubik_resolve_easy/features/settings/settings_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/cubit/simulator_cubit.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/canvas_cube_renderer.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/widgets/cube_viewport.dart';

void main() {
  final services = GetIt.instance;
  final viewport = find.byType(CubeViewport);
  Finder keyed(String key) => find.byKey(ValueKey(key));
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target, warnIfMissed: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  setUp(() {
    services.registerFactory<SimulatorCubit>(
      () => SimulatorCubit(() async => CanvasCubeRenderer()),
      instanceName: 'learning',
    );
    configureDependencies();
  });
  tearDown(() => services.reset());

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(844, 390), 1.3),
    (const Size(768, 1024), 1.3),
    (const Size(1366, 768), 1.0),
  ]) {
    testWidgets(
      'course, guide, practice and playback at $size with scale $scale',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final preferences = services<SettingsCubit>();
        if (size.width >= 700) {
          await preferences.update(
            preferences.state.copyWith(
              themeMode: ThemeMode.light,
              directDrag: false,
            ),
          );
        }
        await tester.pumpWidget(const RubikApp());
        await tester.pumpAndSettle();
        await tap(tester, find.text('Learn'));
        expect(
          tester.widget<InkWell>(keyed('lesson_white-corners')).onTap,
          isNull,
        );
        await tap(tester, keyed('lesson_white-cross'));
        final session = tester.element(viewport).read<LearningCubit>();
        expect(session.state.ready, isTrue);
        await tap(tester, find.byTooltip('Move notation'));
        expect(find.text('Upper · white'), findsOneWidget);
        await tap(tester, find.byType(CloseButton));
        await tap(tester, find.text('Hint'));
        expect(session.state.showHint, isTrue);
        await tap(tester, find.text('Check'));
        expect(session.state.checked, isTrue);
        await tap(tester, keyed('algorithm_0'));
        expect(session.state.complete, isTrue);
        await tap(tester, keyed('advance_step'));
        expect(session.state.stepIndex, 1);
        await tap(tester, find.text('Demo'));
        await tap(tester, find.byTooltip('Play'));
        expect(session.state.finished, isTrue);
        await tap(tester, find.text('Practice'));
        expect(session.state.complete, isFalse);
        await tap(tester, keyed('practice_D'));
        await tap(tester, keyed('practice_R2'));
        expect(session.state.complete, isTrue);
        expect(preferences.state.totalMoves, 0);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(session.isClosed, isTrue);
        expect(services<CourseCubit>().state.stepIndex, 2);
        await tap(tester, find.text('Reset learning progress'));
        await tap(tester, find.text('Reset'));
        expect(services<CourseCubit>().state.stepIndex, 0);
      },
    );
  }

  testWidgets('long algorithm uses the yellow-up frame and scrolls on mobile', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final course = services<CourseCubit>();
    for (final lesson in beginnerCourse.take(5)) {
      for (final (index, _) in lesson.steps.indexed) {
        await course.completeStep(lesson, index);
      }
    }
    await tester.pumpWidget(const RubikApp());
    await tap(tester, find.text('Learn'));
    await tap(tester, keyed('lesson_yellow-corners'));
    final session = tester.element(viewport).read<LearningCubit>();
    await tap(tester, find.byTooltip('Move notation'));
    expect(find.text('Upper · yellow'), findsOneWidget);
    await tap(tester, find.byType(CloseButton));
    for (final (index, _) in session.state.step.algorithm.indexed) {
      expect(session.state.suggestedIndex, index);
      await tap(tester, keyed('algorithm_$index'));
    }
    expect(session.state.complete, isTrue);
    expect(course.state.stepIndex, 1);
  });
}
