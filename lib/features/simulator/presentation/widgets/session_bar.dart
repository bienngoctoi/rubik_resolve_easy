import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/studio_widgets.dart';
import '../cubit/simulator_cubit.dart';

class SessionBar extends StatelessWidget {
  const SessionBar({super.key});

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<SimulatorCubit, SimulatorState>(
    buildWhen: (previous, current) =>
        previous.status != current.status ||
        !identical(previous.cubeState, current.cubeState) ||
        previous.isScrambling != current.isScrambling ||
        previous.awaitingFirstMove != current.awaitingFirstMove,
    builder: (context, state) {
      if (state.status != SimulatorStatus.ready) return const SizedBox.shrink();
      final solved = state.isSolved && !state.isScrambling;
      final tone = solved ? context.colors.primary : context.colors.secondary;
      return Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 2,
                child: _Metric(
                  'Moves',
                  Text('${state.moveCount}', key: const ValueKey('move_count')),
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    Icon(
                      solved
                          ? Icons.check_circle_outline_rounded
                          : Icons.shuffle_rounded,
                      color: tone,
                      size: 18,
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        state.isScrambling
                            ? 'Scrambling'
                            : solved
                            ? 'Solved'
                            : 'Scrambled',
                        key: const ValueKey('cube_status'),
                        textAlign: TextAlign.center,
                        style: context.type.titleSmall?.copyWith(color: tone),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: _Metric(
                  'Time',
                  BlocSelector<SimulatorCubit, SimulatorState, Duration>(
                    selector: (state) => state.elapsed,
                    builder: (context, elapsed) => Text(
                      formatTime(elapsed),
                      key: const ValueKey('elapsed'),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (state.awaitingFirstMove &&
              MediaQuery.sizeOf(context).height >= 620)
            Text(
              'First move starts the timer',
              style: context.type.bodySmall,
              textAlign: TextAlign.center,
            ),
        ],
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: context.type.bodySmall),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: DefaultTextStyle(
          style: context.type.titleLarge!.copyWith(
            fontFeatures: Studio.numbers,
            color: context.colors.onSurface,
          ),
          child: value,
        ),
      ),
    ],
  );
}
