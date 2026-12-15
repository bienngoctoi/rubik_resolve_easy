import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/studio_widgets.dart';
import '../../../settings/settings_cubit.dart';
import '../../../simulator/presentation/cubit/simulator_cubit.dart';
import '../../../simulator/presentation/widgets/cube_viewport.dart';
import '../../domain/learning_lesson.dart';
import '../cubit/course_cubit.dart';
import '../cubit/learning_cubit.dart';
import '../widgets/lesson_panel.dart';
import '../widgets/notation_guide.dart';
import 'learning_home_page.dart';

class LessonDetailPage extends StatefulWidget {
  const LessonDetailPage._(this.lesson);
  final LearningLesson lesson;

  static Widget route(BuildContext context) {
    final lesson = ModalRoute.of(context)?.settings.arguments;
    final course = context.read<CourseCubit>();
    if (lesson is! LearningLesson || !course.state.isUnlocked(lesson)) {
      return const LearningHomePage();
    }
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              GetIt.instance<SimulatorCubit>(instanceName: 'learning')
                ..initialize(),
        ),
        BlocProvider(
          create: (context) => LearningCubit(
            context.read<SimulatorCubit>(),
            course,
            lesson,
            context.read<SettingsCubit>().state,
          ),
        ),
      ],
      child: LessonDetailPage._(lesson),
    );
  }

  @override
  State<LessonDetailPage> createState() => _LessonDetailPageState();
}

class _LessonDetailPageState extends State<LessonDetailPage> {
  late final _view = CubeViewportController(
    flipX: widget.lesson.frame == LessonFrame.whiteUp,
    flipY: widget.lesson.frame == LessonFrame.yellowUp,
    moveLabel: (move) => widget.lesson.frame.convert(move).notation,
  );

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: StudioBar(widget.lesson.title),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final wide =
                  bounds.maxWidth >= 800 ||
                  bounds.maxWidth > bounds.maxHeight * 1.35;
              final cube = Stack(
                fit: StackFit.expand,
                children: [
                  CubeViewport(
                    controller: _view,
                    sensitivity: context
                        .read<SettingsCubit>()
                        .state
                        .sensitivity,
                  ),
                  Positioned(
                    right: Studio.gap,
                    top: 0,
                    child: IconButton(
                      onPressed: _view.resetCamera,
                      tooltip: 'Reset camera',
                      icon: const Icon(Icons.center_focus_strong_rounded),
                    ),
                  ),
                  Positioned(
                    left: Studio.gap,
                    top: 0,
                    child: IconButton(
                      onPressed: () {
                        context.read<LearningCubit>().pause();
                        showNotationGuide(context, widget.lesson.frame);
                      },
                      tooltip: 'Move notation',
                      icon: const Icon(Icons.help_outline_rounded),
                    ),
                  ),
                ],
              );
              return Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                children: [
                  Expanded(flex: wide ? 6 : 4, child: cube),
                  Expanded(
                    flex: wide ? 5 : 6,
                    child: BlocBuilder<LearningCubit, LearningState>(
                      builder: (context, state) => LessonPanel(
                        key: ValueKey(state.stepIndex),
                        state: state,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
