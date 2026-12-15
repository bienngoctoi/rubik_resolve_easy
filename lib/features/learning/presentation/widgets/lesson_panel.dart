import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../simulator/domain/models/cube_move.dart';
import '../../domain/lesson_evaluator.dart';
import '../cubit/learning_cubit.dart';
import 'demo_controls.dart';
import 'practice_controls.dart';

class LessonPanel extends StatelessWidget {
  const LessonPanel({super.key, required this.state});
  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final lesson = state.lesson;
    final step = state.step;
    final cubit = context.read<LearningCubit>();
    return Padding(
      padding: const EdgeInsets.all(Studio.small),
      child: Card(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Studio.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Studio.small,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Practice')),
                  ButtonSegment(value: true, label: Text('Demo')),
                ],
                showSelectedIcon: false,
                selected: {state.demo},
                onSelectionChanged: state.ready
                    ? (selected) => cubit.setDemo(selected.single)
                    : null,
              ),
              Text(
                'Step ${state.stepIndex + 1} of ${lesson.steps.length}  ·  ${lesson.minutes} min',
                style: context.type.labelLarge?.copyWith(
                  color: context.colors.secondary,
                ),
              ),
              LinearProgressIndicator(
                value:
                    (state.stepIndex + (state.complete ? 1 : 0)) /
                    lesson.steps.length,
                borderRadius: Studio.radius,
              ),
              Text(step.title, style: context.type.titleLarge),
              if (!state.demo) Text(step.instruction),
              Text(
                lesson.frame.instruction,
                style: context.type.labelMedium?.copyWith(
                  color: context.colors.tertiary,
                ),
              ),
              if (!state.demo && !state.complete)
                Text(
                  'Tap a move or turn the cube',
                  style: context.type.bodySmall,
                ),
              MoveStrip(
                moves: step.algorithm,
                current: state.suggestedIndex,
                onMove: !state.demo && state.canAct && !state.complete
                    ? cubit.turn
                    : null,
              ),
              if (state.error != null)
                Text(
                  state.error!,
                  style: TextStyle(color: context.colors.error),
                ),
              if (state.demo)
                DemoControls(state)
              else ...[
                _Feedback(state),
                if (state.complete)
                  FilledButton.icon(
                    key: const ValueKey('advance_step'),
                    onPressed: state.lastStep
                        ? () => Navigator.pop(context)
                        : cubit.nextStep,
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(state.lastStep ? 'Finish lesson' : 'Next step'),
                  ),
                PracticeControls(state),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MoveStrip extends StatelessWidget {
  const MoveStrip({super.key, required this.moves, this.current, this.onMove});
  final List<CubeMove> moves;
  final int? current;
  final ValueChanged<CubeMove>? onMove;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 5,
    runSpacing: 5,
    children: [
      for (final (index, move) in moves.indexed)
        Material(
          color: current == index
              ? context.colors.primary
              : context.colors.surfaceContainerHigh,
          borderRadius: Studio.control,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('algorithm_$index'),
            onTap: onMove == null ? null : () => onMove!(move),
            child: Container(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              padding: const EdgeInsets.all(6),
              child: Text(
                move.notation,
                textAlign: TextAlign.center,
                style: context.type.titleSmall?.copyWith(
                  height: 2.4,
                  color: current == index
                      ? context.colors.onPrimary
                      : context.colors.onSurface,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _Feedback extends StatelessWidget {
  const _Feedback(this.state);
  final LearningState state;
  @override
  Widget build(BuildContext context) {
    final complete = state.complete;
    final result = state.result;
    final details = state.checked || state.showHint;
    final color = complete
        ? context.colors.primary
        : details
        ? context.colors.tertiary
        : context.colors.onSurfaceVariant;
    final message = switch (result.status) {
      CheckpointStatus.completed =>
        state.lastStep ? 'Lesson complete' : 'Step complete',
      CheckpointStatus.incomplete => 'Keep going',
      CheckpointStatus.incorrectPosition => 'Check the positions',
      CheckpointStatus.incorrectOrientation => 'Check the sticker directions',
    };
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              Icon(
                complete
                    ? Icons.check_circle_rounded
                    : Icons.track_changes_rounded,
                color: color,
                size: 20,
              ),
              Expanded(
                child: Text(
                  state.busy
                      ? 'Turning…'
                      : (complete || details
                            ? message
                            : state.lesson.goal.objective),
                  style: context.type.bodySmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
          if (!complete && details && result.hint != null) Text(result.hint!),
          if (!complete && state.showHint) ...[
            Text(state.step.hint, style: context.type.bodySmall),
            if (state.suggestedIndex case final index?)
              Text(
                'Try ${state.step.algorithm[index]}. ${state.step.explanations[index]}',
                style: context.type.titleSmall,
              )
            else
              const Text(
                'Your turns differ from the example. Keep exploring, undo a turn or reset the step to follow the guide.',
              ),
          ],
        ],
      ),
    );
  }
}
