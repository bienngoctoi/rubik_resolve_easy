import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../cubit/learning_cubit.dart';

class DemoControls extends StatelessWidget {
  const DemoControls(this.state, {super.key});
  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LearningCubit>();
    final step = state.step;
    final count = step.algorithm.length;
    final move = step.algorithm[state.cursor];
    final label = state.reversing
        ? 'Undo $move'
        : state.finished
        ? 'Demo complete'
        : 'Move ${state.cursor + 1} of $count  ·  $move';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Studio.gap,
      children: [
        Text(label, style: context.type.titleMedium),
        LinearProgressIndicator(
          value: state.played / count,
          borderRadius: Studio.control,
        ),
        Text(
          state.finished
              ? 'Switch to Practice to try it yourself.'
              : state.reversing
              ? 'Return to the previous position.'
              : step.explanations[state.cursor],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Studio.small,
          runSpacing: Studio.small,
          children: [
            IconButton(
              tooltip: 'Restart demo',
              onPressed: state.ready ? cubit.reset : null,
              icon: const Icon(Icons.replay_rounded),
            ),
            IconButton(
              tooltip: 'Previous move',
              onPressed: state.canStep && state.played > 0
                  ? cubit.previousMove
                  : null,
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            IconButton.filled(
              tooltip: state.playing
                  ? 'Pause'
                  : state.paused
                  ? 'Resume'
                  : 'Play',
              onPressed: state.playing
                  ? cubit.pause
                  : state.canStep && !state.finished
                  ? cubit.play
                  : null,
              style: IconButton.styleFrom(
                backgroundColor: context.colors.primary,
                foregroundColor: context.colors.onPrimary,
              ),
              icon: Icon(
                state.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
            ),
            IconButton(
              tooltip: 'Next move',
              onPressed: state.canStep && !state.finished
                  ? cubit.nextMove
                  : null,
              icon: const Icon(Icons.skip_next_rounded),
            ),
            PopupMenuButton<double>(
              tooltip: 'Playback speed',
              initialValue: state.speed,
              onSelected: cubit.setSpeed,
              itemBuilder: (_) => [
                for (final speed in LearningCubit.speeds)
                  PopupMenuItem(value: speed, child: Text('$speed×')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 15,
                  horizontal: 8,
                ),
                child: Text('${state.speed}×', style: context.type.titleSmall),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
