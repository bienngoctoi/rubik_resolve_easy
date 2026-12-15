import 'learning_lesson.dart';

final class LearningProgress {
  LearningProgress.initial(List<LearningLesson> course)
    : this._(List.unmodifiable(course), const {}, 0);

  LearningProgress._(this._course, this.completedAt, this.stepIndex);

  factory LearningProgress.restore(
    List<LearningLesson> course, {
    required Map<String, DateTime> completedAt,
    required String? currentLessonId,
    required int stepIndex,
  }) {
    final completed = <String, DateTime>{};
    for (final lesson in course) {
      final date = completedAt[lesson.id];
      if (date == null) break;
      completed[lesson.id] = date;
    }
    final next = course.elementAtOrNull(completed.length);
    final resume =
        next != null &&
        next.id == currentLessonId &&
        stepIndex >= 0 &&
        stepIndex < next.steps.length;
    return LearningProgress._(
      List.unmodifiable(course),
      Map.unmodifiable(completed),
      resume ? stepIndex : 0,
    );
  }

  final List<LearningLesson> _course;
  final Map<String, DateTime> completedAt;
  final int stepIndex;

  int get completedCount => completedAt.length;
  LearningLesson? get _current => _course.elementAtOrNull(completedCount);
  String? get currentLessonId => _current?.id;

  double get fraction {
    final current = _current;
    if (current == null) return 1;
    return (completedCount + stepIndex / current.steps.length) / _course.length;
  }

  bool isCompleted(LearningLesson lesson) => completedAt.containsKey(lesson.id);
  bool isUnlocked(LearningLesson lesson) =>
      isCompleted(lesson) || lesson.id == currentLessonId;

  LearningProgress completeStep(LearningLesson lesson, int index) {
    final current = _current;
    if (current == null || current.id != lesson.id || index != stepIndex) {
      return this;
    }
    if (index + 1 < current.steps.length) {
      return LearningProgress._(_course, completedAt, index + 1);
    }
    return LearningProgress._(
      _course,
      Map.unmodifiable({...completedAt, current.id: DateTime.now().toUtc()}),
      0,
    );
  }
}
