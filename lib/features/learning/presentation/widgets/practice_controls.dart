import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../simulator/domain/models/cube_face.dart';
import '../../../simulator/domain/models/cube_move.dart';
import '../cubit/learning_cubit.dart';

class PracticeControls extends StatelessWidget {
  const PracticeControls(this.state, {super.key});
  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LearningCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Studio.small,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 4,
          spacing: 4,
          children: [
            IconButton(
              tooltip: 'Undo',
              onPressed: state.canAct && state.history.undoMove != null
                  ? cubit.undo
                  : null,
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: 'Reset step',
              onPressed: state.ready ? cubit.reset : null,
              icon: const Icon(Icons.restart_alt_rounded),
            ),
            TextButton.icon(
              onPressed: state.complete ? null : cubit.toggleHint,
              icon: const Icon(Icons.lightbulb_outline),
              label: Text(state.showHint ? 'Hide hint' : 'Hint'),
            ),
            OutlinedButton(
              onPressed: state.canAct && !state.complete ? cubit.check : null,
              child: const Text('Check'),
            ),
          ],
        ),
        if (state.history.moves.isNotEmpty)
          Text(
            'Your moves  ${state.history.moves.reversed.take(10).toList().reversed.map(state.lesson.frame.convert).join('  ')}',
            style: context.type.bodySmall,
          ),
        LayoutBuilder(
          builder: (context, bounds) {
            final columns = bounds.maxWidth >= 308 ? 6 : 3;
            return Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final turns in [1, 3, 2])
                  for (final face in CubeFace.values)
                    SizedBox(
                      width: (bounds.maxWidth - 4 * (columns - 1)) / columns,
                      child: _turnButton(cubit, CubeMove(face, turns)),
                    ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _turnButton(LearningCubit cubit, CubeMove move) => OutlinedButton(
    key: ValueKey('practice_${move.notation}'),
    onPressed: state.canAct ? () => cubit.turn(move) : null,
    style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
    child: Text(move.notation),
  );
}
