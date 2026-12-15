import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/studio_widgets.dart';
import '../../data/beginner_course.dart';
import '../../domain/learning_lesson.dart';
import '../cubit/course_cubit.dart';

class LearningHomePage extends StatelessWidget {
  const LearningHomePage({super.key});

  Future<void> _reset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset learning progress?'),
        content: const Text(
          'This clears completed lessons and returns you to the first exercise. Your Simulator records stay saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<CourseCubit>().reset();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const StudioBar('Learn Rubik'),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: BlocBuilder<CourseCubit, LearningProgress>(
            builder: (context, progress) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Studio.inset,
                Studio.small,
                Studio.inset,
                32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Studio.gap,
                children: [
                  _CourseCard(progress),
                  Padding(
                    padding: const EdgeInsets.only(top: Studio.small),
                    child: Text(
                      'Learning path',
                      style: context.type.titleMedium,
                    ),
                  ),
                  for (final (index, lesson) in beginnerCourse.indexed)
                    _LessonCard(lesson, index + 1, progress),
                  if (progress.fraction > 0)
                    TextButton.icon(
                      onPressed: () => _reset(context),
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset learning progress'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CourseCard extends StatelessWidget {
  const _CourseCard(this.progress);
  final LearningProgress progress;

  @override
  Widget build(BuildContext context) => Card(
    color: Color.alphaBlend(
      context.colors.secondary.withValues(alpha: .12),
      context.colors.surfaceContainer,
    ),
    child: Padding(
      padding: const EdgeInsets.all(Studio.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Studio.gap,
        children: [
          Row(
            children: [
              TintedIcon(Icons.school_outlined, context.colors.secondary),
              const SizedBox(width: Studio.gap),
              Expanded(
                child: Text('Beginner · 3×3', style: context.type.titleLarge),
              ),
            ],
          ),
          const Text(
            'Solve one layer at a time. Watch a demo or try each case yourself. Complete every exercise to unlock the next lesson.',
          ),
          LinearProgressIndicator(
            value: progress.fraction,
            minHeight: 8,
            borderRadius: Studio.control,
          ),
          Text(
            '${progress.completedCount} of ${beginnerCourse.length} lessons complete  ·  ${(100 * progress.fraction).round()}%',
            style: context.type.titleSmall,
          ),
        ],
      ),
    ),
  );
}

class _LessonCard extends StatelessWidget {
  const _LessonCard(this.lesson, this.number, this.progress);
  final LearningLesson lesson;
  final int number;
  final LearningProgress progress;

  @override
  Widget build(BuildContext context) {
    final unlocked = progress.isUnlocked(lesson);
    final complete = progress.isCompleted(lesson);
    final accent = complete
        ? context.colors.tertiary
        : unlocked
        ? context.colors.primary
        : context.colors.onSurfaceVariant;
    final status = complete
        ? 'Completed · Replay'
        : !unlocked
        ? 'Locked'
        : progress.stepIndex == 0
        ? 'Start'
        : 'Continue · Step ${progress.stepIndex + 1}';
    return Card(
      shape: unlocked && !complete
          ? RoundedRectangleBorder(
              borderRadius: Studio.radius,
              side: BorderSide(color: accent),
            )
          : null,
      child: InkWell(
        key: ValueKey('lesson_${lesson.id}'),
        onTap: unlocked
            ? () =>
                  Navigator.pushNamed(context, Routes.lesson, arguments: lesson)
            : null,
        child: Padding(
          padding: const EdgeInsets.all(Studio.inset),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Studio.gap,
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: accent.withValues(alpha: .12),
                foregroundColor: accent,
                child: complete
                    ? const Icon(Icons.check_rounded)
                    : Text(
                        number.toString().padLeft(2, '0'),
                        style: context.type.titleSmall?.copyWith(color: accent),
                      ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 5,
                  children: [
                    Text(lesson.title, style: context.type.titleMedium),
                    if (unlocked)
                      Text(lesson.description, style: context.type.bodySmall),
                    Text(
                      '$status  ·  ${lesson.minutes} min',
                      style: context.type.labelMedium?.copyWith(color: accent),
                    ),
                  ],
                ),
              ),
              Icon(
                unlocked
                    ? Icons.arrow_forward_rounded
                    : Icons.lock_outline_rounded,
                color: accent,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
