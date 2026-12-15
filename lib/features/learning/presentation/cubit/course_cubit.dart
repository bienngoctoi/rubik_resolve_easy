import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/beginner_course.dart';
import '../../data/learning_progress_storage.dart';
import '../../domain/learning_lesson.dart';
import '../../domain/learning_progress.dart';

export '../../domain/learning_progress.dart';

final class CourseCubit extends Cubit<LearningProgress> {
  CourseCubit({SharedPreferencesAsync? storage})
    : _storage = LearningProgressStorage(storage),
      super(LearningProgress.initial(beginnerCourse));

  final LearningProgressStorage _storage;

  Future<void> load() async {
    final initial = state;
    final saved = await _storage.load(beginnerCourse);
    if (!isClosed &&
        identical(initial, state) &&
        saved != null &&
        saved.fraction > state.fraction) {
      emit(saved);
    }
  }

  Future<void> completeStep(LearningLesson lesson, int index) =>
      _save(state.completeStep(lesson, index));

  Future<void> reset() => _save(LearningProgress.initial(beginnerCourse));

  Future<void> _save(LearningProgress next) {
    if (isClosed || identical(next, state)) {
      return _storage.pending ?? Future.value();
    }
    emit(next);
    return _storage.save(next);
  }

  @override
  Future<void> close() async {
    await super.close();
    final pending = _storage.pending;
    if (pending != null) await pending;
  }
}
