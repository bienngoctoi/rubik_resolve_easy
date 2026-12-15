import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../app/widgets/studio_widgets.dart';
import '../learning/presentation/cubit/course_cubit.dart';
import '../settings/settings_cubit.dart';
import 'hero_cube.dart';
import 'preview_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Studio.pageWidth),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Studio.gutter,
              Studio.inset,
              Studio.gutter,
              32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _BrandMark(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Rubik Studio',
                        style: context.type.titleLarge,
                      ),
                    ),
                    const SettingsButton(),
                  ],
                ),
                const SizedBox(height: Studio.gutter),
                const _SimulatorCard(),
                const _Heading('Explore'),
                LayoutBuilder(
                  builder: (context, bounds) {
                    final tiles = [
                      for (final feature in Preview.values)
                        _FeatureCard(feature),
                    ];
                    if (bounds.maxWidth <
                        310 * MediaQuery.textScalerOf(context).scale(1)) {
                      return Column(spacing: Studio.gap, children: tiles);
                    }
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Studio.gap,
                        children: [
                          for (final tile in tiles) Expanded(child: tile),
                        ],
                      ),
                    );
                  },
                ),
                const _Heading('Your progress'),
                BlocBuilder<SettingsCubit, StudioSettings>(
                  builder: (context, state) => ProgressCard(
                    solves: state.totalSolves,
                    moves: state.totalMoves,
                    best: state.bestTime,
                    learningProgress: context.select(
                      (CourseCubit course) => course.state.fraction,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: Studio.gap),
    child: Text(text, style: context.type.titleMedium),
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.14,
    child: SizedBox.square(
      dimension: 34,
      child: GridView.count(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        crossAxisCount: 2,
        mainAxisSpacing: 3,
        crossAxisSpacing: 3,
        children: [
          for (final color in [
            Studio.violet,
            Studio.lime,
            Studio.aqua,
            const Color(0xffff9261),
          ])
            DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SimulatorCard extends StatelessWidget {
  const _SimulatorCard();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth > 550;
      final size = (bounds.maxWidth * (wide ? .48 : .7)).clamp(175.0, 365.0);
      final art = SizedBox(height: size, child: const HeroCube());
      void open() => Navigator.pushNamed(context, Routes.simulator);
      final copy = Padding(
        padding: EdgeInsets.fromLTRB(
          wide ? 36 : 20,
          wide ? 32 : 0,
          20,
          wide ? 32 : 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: wide
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Text(
              'Classic 3×3',
              textAlign: TextAlign.center,
              style: context.type.headlineLarge?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(
              'Rotate, scramble and solve a 3D cube.',
              textAlign: wide ? TextAlign.left : TextAlign.center,
              style: context.type.bodyMedium?.copyWith(
                color: const Color(0xffe3defd),
              ),
            ),
            const SizedBox(height: Studio.inset),
            SizedBox(
              width: wide ? 192 : double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('play_now'),
                onPressed: open,
                icon: const Icon(Icons.play_arrow_rounded, size: 26),
                label: const Text('Play now'),
              ),
            ),
          ],
        ),
      );
      return ClipRRect(
        borderRadius: Studio.radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: wide
                  ? const Alignment(.52, -.25)
                  : const Alignment(0, -.48),
              radius: wide ? 1.54 : .92,
              colors: const [
                Color(0xff947bff),
                Color(0xff56439f),
                Color(0xff2b2354),
              ],
            ),
            border: Border.all(color: const Color(0x408f89ff)),
            borderRadius: Studio.radius,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: open,
              excludeFromSemantics: true,
              canRequestFocus: false,
              child: Stack(
                children: [
                  if (wide)
                    Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 48),
                            child: copy,
                          ),
                        ),
                        Expanded(child: art),
                      ],
                    )
                  else
                    Column(children: [const SizedBox(height: 20), art, copy]),
                  Positioned(
                    left: wide ? 36 : 16,
                    top: wide ? 28 : 16,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x5e19133c),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.sports_esports_outlined,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Simulator',
                              style: context.type.labelMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard(this.feature);
  final Preview feature;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: () => Navigator.pushNamed(context, feature.route),
      child: Padding(
        padding: const EdgeInsets.all(Studio.inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TintedIcon(feature.icon, feature.color(context)),
                const Spacer(),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 19,
                  color: context.colors.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: Studio.gap),
            Text(feature.title, style: context.type.titleMedium),
            const SizedBox(height: 4),
            Text(feature.description, style: context.type.bodySmall),
            const SizedBox(height: Studio.gap),
            Text(
              feature == Preview.learn ? 'Beginner course' : 'Coming soon',
              style: context.type.labelMedium?.copyWith(
                color: feature.color(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ProgressCard extends StatelessWidget {
  const ProgressCard({
    super.key,
    required this.solves,
    required this.moves,
    this.best,
    this.learningProgress,
  });

  final int solves;
  final int moves;
  final Duration? best;
  final double? learningProgress;

  @override
  Widget build(BuildContext context) {
    final values = [
      (Icons.emoji_events_outlined, 'Solves', '$solves'),
      (
        Icons.timer_outlined,
        'Best time',
        best == null ? '—' : formatTime(best!),
      ),
      (Icons.sync_rounded, 'Moves', '$moves'),
      if (learningProgress != null)
        (
          Icons.school_outlined,
          'Learning',
          '${(100 * learningProgress!).round()}%',
        ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Studio.inset),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final stacked =
                bounds.maxWidth <
                values.length * 100 * MediaQuery.textScalerOf(context).scale(1);
            return Wrap(
              runSpacing: Studio.gap,
              children: [
                for (final (icon, label, value) in values)
                  SizedBox(
                    width: bounds.maxWidth / (stacked ? 1 : values.length),
                    child: Flex(
                      direction: stacked ? Axis.horizontal : Axis.vertical,
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 5,
                      children: [
                        Icon(icon, color: context.colors.secondary),
                        Text(
                          value,
                          style: context.type.titleMedium?.copyWith(
                            fontFeatures: Studio.numbers,
                          ),
                        ),
                        Text(label, style: context.type.bodySmall),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
