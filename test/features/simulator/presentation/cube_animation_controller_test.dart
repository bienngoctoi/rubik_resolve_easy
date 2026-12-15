import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_history.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/controllers/cube_animation_controller.dart';

void main() {
  const engine = CubeEngine();
  final r = CubeMove(CubeFace.right);
  final u = CubeMove(CubeFace.up);
  final f2 = CubeMove(CubeFace.front, 2);

  late _RecordingTarget target;
  late CubeAnimationController controller;

  setUp(() {
    target = _RecordingTarget();
    controller = CubeAnimationController(target: target);
  });
  tearDown(() => controller.dispose());

  test('pause preserves an in-flight turn, its elapsed time and queue', () {
    controller.enqueueAll([r, u]);
    controller.advance(0.1);
    controller.setPaused(true);
    expect(controller.paused, isTrue);
    expect(controller.isBusy, isTrue);
    expect(controller.hasWork, isFalse);
    expect(controller.advance(20), isFalse);
    expect(target.samples, hasLength(1));
    expect(controller.history, isEmpty);
    expect(controller.pendingCount, 1);

    controller.setPaused(false);
    expect(controller.hasWork, isTrue);
    controller.advance(0.15);
    expect(controller.history, [r]);
    _drain(controller);
    expect(controller.history, [r, u]);
    expect(target.matches(controller.cubeState), isTrue);
  });

  test('cancellation unpauses the queue before the first frame', () {
    controller.enqueue(r);
    controller.setPaused(true);
    expect(controller.advance(10), isFalse);
    controller.clearPending();
    expect(controller.paused, isFalse);
    controller.enqueue(r);
    controller.setPaused(true);
    controller.cancelActive();
    expect(controller.paused, isFalse);
    expect(controller.isBusy, isFalse);
    controller.enqueue(u);
    _drain(controller);
    expect(controller.history, [u]);
  });

  test(
    'loading history replaces a paused scramble and restores undo and redo',
    () {
      final setup = engine.apply(CubeState.solved(), f2);
      final practice = CubeHistory.fromState(setup).apply(r).apply(u).undo();
      controller.scramble(length: 3, random: math.Random(14));
      controller.advance(0.1);
      controller.setPaused(true);
      controller.loadHistory(practice);
      expect(controller.paused, isFalse);
      expect(controller.isBusy, isFalse);
      expect(controller.isScrambling, isFalse);
      expect(controller.scrambleNotation, isEmpty);
      expect(controller.committedHistory, same(practice));
      expect(target.matches(practice.state), isTrue);
      expect(controller.canRedo, isTrue);
      controller.undo();
      _drain(controller);
      expect(controller.cubeState, setup);
      expect(controller.canUndo, isFalse);
      expect(controller.redoCount, 2);
    },
  );

  test('a failed load preserves committed history and permits retry', () {
    final before = controller.committedHistory;
    final practice = before.apply(r);
    target.failNextMatch = true;
    controller.loadHistory(practice);
    expect(controller.isFaulted, isTrue);
    expect(controller.committedHistory, same(before));
    controller.loadHistory(practice);
    expect(controller.isFaulted, isFalse);
    expect(controller.error, isNull);
    expect(controller.committedHistory, same(practice));
    expect(target.matches(practice.state), isTrue);
  });

  test('queued moves commit in order and never commit a partial turn', () {
    final solved = controller.cubeState;
    final sequence = [r, u, f2];
    controller.enqueueAll(sequence);
    expect(controller.isBusy, isTrue);
    expect(controller.history, isEmpty);

    controller.advance(0.05);
    expect(controller.isAnimating, isTrue);
    expect(controller.cubeState, solved);
    expect(controller.history, isEmpty);
    expect(target.samples, isNotEmpty);
    expect(target.samples.every((sample) => sample.move == r), isTrue);
    expect(target.samples.every((sample) => sample.before == solved), isTrue);

    _drain(controller);
    var expected = solved;
    final expectedCommits = <CubeState>[];
    for (final move in sequence) {
      expected = engine.apply(expected, move);
      expectedCommits.add(expected);
    }
    expect(target.synchronized.skip(1), orderedEquals(expectedCommits));
    expect(controller.cubeState, expected);
    expect(target.matches(expected), isTrue);
    expect(controller.history, orderedEquals(sequence));
    expect(controller.pendingCount, 0);
    expect(controller.isBusy, isFalse);
  });

  test('configured duration controls commit time and easing endpoint', () {
    controller.dispose();
    target = _RecordingTarget();
    controller = CubeAnimationController(
      target: target,
      quarterTurnDuration: const Duration(seconds: 1),
    );
    final solved = controller.cubeState;
    controller.enqueue(r);
    controller.advance(0.25);
    expect(controller.cubeState, solved);
    expect(target.samples.last.angle.abs(), greaterThan(0));
    expect(target.samples.last.angle.abs(), lessThan(math.pi / 2));
    controller.advance(0.74);
    expect(controller.cubeState, solved);
    controller.advance(0.02);
    expect(controller.cubeState, engine.apply(solved, r));
    expect(target.matches(controller.cubeState), isTrue);
  });

  test('clearPending lets the active move finish without the queued moves', () {
    final solved = controller.cubeState;
    controller.enqueueAll([r, u, f2]);
    controller.advance(0.05);
    controller.clearPending();
    expect(controller.pendingCount, 0);
    expect(controller.isAnimating, isTrue);
    _drain(controller);
    expect(controller.cubeState, engine.apply(solved, r));
    expect(controller.history, [r]);
  });

  test(
    'a long frame consumes the queue in order without dropping elapsed time',
    () {
      final solved = controller.cubeState;
      final sequence = [r, u, f2, r.inverse, u.inverse];
      controller.enqueueAll(sequence);
      controller.advance(10);
      expect(controller.isBusy, isFalse);
      expect(controller.history, orderedEquals(sequence));
      expect(controller.cubeState, engine.applySequence(solved, sequence));
      expect(target.matches(controller.cubeState), isTrue);
    },
  );

  test('cancelling an active turn restores the last committed pose', () {
    controller.enqueue(u);
    _drain(controller);
    final committed = controller.cubeState;
    controller.enqueue(r);
    controller.advance(0.1);
    controller.cancelActive();
    expect(controller.cubeState, committed);
    expect(target.matches(committed), isTrue);
    expect(controller.isAnimating, isFalse);
    expect(controller.history, [u]);
  });

  test('undo animates an inverse and redo restores the original move', () {
    final solved = controller.cubeState;
    controller.enqueueAll([r, u]);
    _drain(controller);
    final afterBoth = controller.cubeState;

    controller.undo();
    expect(controller.cubeState, afterBoth);
    _drain(controller);
    expect(controller.cubeState, engine.apply(solved, r));
    expect(controller.history, [r]);
    expect(controller.redoCount, 1);
    expect(target.samples.last.move, u.inverse);

    controller.redo();
    _drain(controller);
    expect(controller.cubeState, afterBoth);
    expect(controller.history, [r, u]);
    expect(controller.redoCount, 0);
    expect(target.matches(afterBoth), isTrue);
  });

  test(
    'failed redo keeps its branch and a successful retry clears the error',
    () {
      controller.enqueueAll([r, u]);
      _drain(controller);
      final expected = controller.cubeState;
      controller.undo();
      _drain(controller);
      final before = controller.cubeState;

      target.failNextMatch = true;
      controller.redo();
      _drain(controller);
      expect(controller.error, isNotNull);
      expect(controller.cubeState, same(before));
      expect(controller.history, [r]);
      expect(controller.redoCount, 1);
      expect(target.matches(before), isTrue);

      controller.redo();
      _drain(controller);
      expect(controller.error, isNull);
      expect(controller.cubeState, expected);
      expect(controller.history, [r, u]);
      expect(controller.redoCount, 0);
    },
  );

  test('a new move after undo clears the redo branch on commit', () {
    controller.enqueueAll([r, u]);
    _drain(controller);
    controller.undo();
    _drain(controller);
    expect(controller.canRedo, isTrue);
    controller.enqueue(f2);
    _drain(controller);
    expect(controller.history, [r, f2]);
    expect(controller.canRedo, isFalse);
    final committed = controller.cubeState;
    controller.redo();
    _drain(controller);
    expect(controller.cubeState, committed);
  });

  test('history operations cannot conflict with queued or active turns', () {
    controller.enqueue(r);
    _drain(controller);
    controller.enqueueAll([u, f2]);
    expect(controller.canUndo, isFalse);
    expect(controller.canRedo, isFalse);
    controller.undo();
    controller.redo();
    _drain(controller);
    expect(controller.history, [r, u, f2]);
  });

  test('reset cancels active work, pending moves and history atomically', () {
    controller.enqueue(r);
    _drain(controller);
    controller.enqueueAll([u, f2]);
    controller.advance(0.1);
    controller.reset();
    expect(controller.cubeState, CubeState.solved());
    expect(target.matches(controller.cubeState), isTrue);
    expect(controller.isBusy, isFalse);
    expect(controller.pendingCount, 0);
    expect(controller.history, isEmpty);
    expect(controller.redoCount, 0);
    controller.advance(10);
    expect(controller.cubeState, CubeState.solved());
  });

  test('preview failure clears work and rolls back without history commit', () {
    final before = controller.cubeState;
    target.failNextPreview = true;
    controller.enqueueAll([r, u]);
    controller.advance(0.1);
    expect(controller.error, isNotNull);
    expect(controller.cubeState, before);
    expect(target.matches(before), isTrue);
    expect(controller.isBusy, isFalse);
    expect(controller.history, isEmpty);

    controller.enqueue(u);
    _drain(controller);
    expect(controller.cubeState, engine.apply(before, u));
  });

  test('failed final synchronization never commits the proposed state', () {
    final before = controller.cubeState;
    controller.enqueueAll([r, u]);
    controller.advance(0.05);
    target.failNextMatch = true;
    _drain(controller);
    expect(controller.error, isNotNull);
    expect(controller.cubeState, before);
    expect(target.matches(before), isTrue);
    expect(controller.history, isEmpty);
    expect(controller.pendingCount, 0);
  });

  test('persistent rollback failure blocks moves until reset can restore', () {
    controller.enqueue(r);
    _drain(controller);
    final committed = controller.cubeState;
    controller.enqueueAll([u, f2]);
    controller.advance(0.05);
    target.failNextPreview = true;
    target.failSynchronize = true;
    controller.advance(0.05);
    expect(controller.isFaulted, isTrue);
    expect(controller.error, contains('reopen'));
    expect(controller.cubeState, committed);
    expect(controller.history, [r]);
    expect(controller.isBusy, isFalse);
    expect(controller.canUndo, isFalse);
    expect(controller.canRedo, isFalse);

    controller.enqueue(f2);
    controller.scramble();
    expect(controller.pendingCount, 0);
    expect(controller.advance(1), isFalse);
    final attemptsBeforeReset = target.synchronizeAttempts;
    controller.reset();
    expect(target.synchronizeAttempts, attemptsBeforeReset + 1);
    expect(controller.isFaulted, isTrue);
    expect(controller.cubeState, committed);
    expect(controller.history, [r]);

    target.failSynchronize = false;
    controller.reset();
    expect(controller.isFaulted, isFalse);
    expect(controller.error, isNull);
    expect(controller.cubeState, CubeState.solved());
    expect(target.matches(controller.cubeState), isTrue);
    expect(controller.history, isEmpty);
    controller.enqueue(u);
    _drain(controller);
    expect(controller.cubeState, engine.apply(CubeState.solved(), u));
  });

  test('cancelling mid undo preserves state and both history stacks', () {
    controller.enqueueAll([r, u, f2]);
    _drain(controller);
    final afterAll = controller.cubeState;
    controller.undo();
    controller.advance(0.1);
    controller.cancelActive();
    expect(controller.cubeState, afterAll);
    expect(target.matches(afterAll), isTrue);
    expect(controller.history, [r, u, f2]);
    expect(controller.redoCount, 0);

    controller.undo();
    _drain(controller);
    final afterTwo = controller.cubeState;
    expect(controller.history, [r, u]);
    expect(controller.redoCount, 1);
    controller.undo();
    controller.advance(0.1);
    controller.cancelActive();
    expect(controller.cubeState, afterTwo);
    expect(target.matches(afterTwo), isTrue);
    expect(controller.history, [r, u]);
    expect(controller.redoCount, 1);
    controller.redo();
    _drain(controller);
    expect(controller.cubeState, afterAll);
    expect(controller.history, [r, u, f2]);
  });

  test('cancelling mid redo preserves state and redo stack order', () {
    controller.enqueueAll([r, u, f2]);
    _drain(controller);
    final afterAll = controller.cubeState;
    controller.undo();
    _drain(controller);
    controller.undo();
    _drain(controller);
    final afterOne = controller.cubeState;
    expect(controller.history, [r]);
    expect(controller.redoCount, 2);

    controller.redo();
    controller.advance(0.1);
    controller.cancelActive();
    expect(controller.cubeState, afterOne);
    expect(target.matches(afterOne), isTrue);
    expect(controller.history, [r]);
    expect(controller.redoCount, 2);
    controller.redo();
    _drain(controller);
    final afterTwo = controller.cubeState;
    expect(controller.history, [r, u]);
    expect(controller.redoCount, 1);

    controller.redo();
    controller.advance(0.1);
    controller.cancelActive();
    expect(controller.cubeState, afterTwo);
    expect(target.matches(afterTwo), isTrue);
    expect(controller.history, [r, u]);
    expect(controller.redoCount, 1);
    controller.redo();
    _drain(controller);
    expect(controller.cubeState, afterAll);
    expect(controller.history, [r, u, f2]);
    expect(controller.redoCount, 0);
  });

  test('gesture preview keeps the engine unchanged then commits one turn', () {
    controller.setTurnMode(true);
    controller.selectFace(CubeFace.front);
    final before = controller.cubeState;
    expect(controller.beginGesture(), isTrue);
    controller.previewGesture(0.7);
    expect(controller.cubeState, before);
    expect(controller.history, isEmpty);
    expect(target.samples.last.move.face, CubeFace.front);
    expect(target.samples.last.angle, closeTo(-0.7 * math.pi / 2, 0.000001));
    controller.finishGesture();
    _drain(controller);
    final f = CubeMove(CubeFace.front);
    expect(controller.cubeState, engine.apply(before, f));
    expect(controller.history, [f]);
    expect(target.matches(controller.cubeState), isTrue);
  });

  test('negative gesture completes a counterclockwise turn', () {
    controller.setTurnMode(true);
    controller.selectFace(CubeFace.right);
    final before = controller.cubeState;
    expect(controller.beginGesture(), isTrue);
    controller.previewGesture(-0.7);
    controller.finishGesture();
    _drain(controller);
    expect(controller.cubeState, engine.apply(before, r.inverse));
    expect(controller.history, [r.inverse]);
  });

  test(
    'incomplete and explicitly cancelled gestures return to exact state',
    () {
      controller.setTurnMode(true);
      final before = controller.cubeState;
      expect(controller.beginGesture(), isTrue);
      controller.previewGesture(0.1);
      controller.finishGesture();
      _drain(controller);
      expect(controller.cubeState, before);
      expect(target.matches(before), isTrue);
      expect(controller.history, isEmpty);

      expect(controller.beginGesture(), isTrue);
      controller.previewGesture(0.9);
      controller.finishGesture(cancel: true);
      _drain(controller);
      expect(controller.cubeState, before);
      expect(target.matches(before), isTrue);
      expect(controller.history, isEmpty);
    },
  );

  test('gestures are blocked in orbit mode and during transitions', () {
    expect(controller.beginGesture(), isFalse);
    controller.setTurnMode(true);
    controller.enqueue(r);
    expect(controller.beginGesture(), isFalse);
    controller.advance(0.1);
    expect(controller.beginGesture(), isFalse);
    _drain(controller);
    expect(controller.beginGesture(), isTrue);
    controller.finishGesture(cancel: true);
    _drain(controller);
  });

  test('negative incomplete gesture eases its negative angle back to zero', () {
    controller.setTurnMode(true);
    controller.selectFace(CubeFace.left); // CW L is +90° about world X.
    final before = controller.cubeState;
    expect(controller.beginGesture(), isTrue);
    controller.previewGesture(-0.2);
    final initialAngle = target.samples.last.angle;
    expect(initialAngle, closeTo(-0.2 * math.pi / 2, 0.000001));
    final firstSample = target.samples.length - 1;
    controller.finishGesture();
    controller.advance(0.02);
    expect(target.samples.last.angle, greaterThan(initialAngle));
    expect(target.samples.last.angle, lessThan(0));
    expect(controller.cubeState, before);
    _drain(controller);
    final angles = target.samples
        .skip(firstSample)
        .map((sample) => sample.angle)
        .toList();
    for (var i = 1; i < angles.length; i++) {
      expect(angles[i], greaterThanOrEqualTo(angles[i - 1]));
      expect(angles[i], lessThanOrEqualTo(0));
    }
    expect(angles.last, closeTo(0, 0.000001));
    expect(controller.cubeState, before);
    expect(target.matches(before), isTrue);
    expect(controller.history, isEmpty);
  });

  test(
    'scramble queues valid moves and reports the same sequence it executes',
    () {
      final before = controller.cubeState;
      controller.scramble(length: 20);
      final notation = controller.scrambleNotation;
      expect(notation.trim().split(RegExp(r'\s+')), hasLength(20));
      _drain(controller);
      expect(controller.history, hasLength(20));
      expect(
        controller.history.map((move) => move.notation).join(' '),
        notation,
      );
      expect(
        controller.cubeState,
        engine.applySequence(before, controller.history),
      );
      expect(target.matches(controller.cubeState), isTrue);
      for (var i = 1; i < controller.history.length; i++) {
        expect(
          controller.history[i].face,
          isNot(controller.history[i - 1].face),
        );
      }
    },
  );

  test('invalid elapsed time cannot corrupt or advance a queued move', () {
    final before = controller.cubeState;
    controller.enqueue(r);
    controller.advance(double.nan);
    controller.advance(double.infinity);
    controller.advance(-1);
    expect(controller.cubeState, before);
    _drain(controller);
    expect(controller.cubeState, engine.apply(before, r));
  });

  test(
    'disposing during a turn rolls back and ignores subsequent commands',
    () {
      final before = controller.cubeState;
      controller.enqueueAll([r, u]);
      controller.advance(0.1);
      controller.dispose();
      expect(target.matches(before), isTrue);
      expect(controller.cubeState, before);
      expect(controller.isBusy, isFalse);
      controller.enqueue(f2);
      controller.undo();
      controller.redo();
      controller.reset();
      expect(controller.advance(10), isFalse);
      expect(controller.cubeState, before);
      expect(controller.history, isEmpty);
    },
  );
}

void _drain(CubeAnimationController controller) {
  for (var frame = 0; frame < 2000 && controller.isBusy; frame++) {
    controller.advance(1 / 60);
  }
  expect(
    controller.isBusy,
    isFalse,
    reason: 'The queue must reach an idle state.',
  );
}

class _RecordingTarget implements CubeAnimationTarget {
  CubeState state = CubeState.solved();
  final synchronized = <CubeState>[];
  final samples = <_Sample>[];
  bool failNextPreview = false;
  bool failNextMatch = false;
  bool failSynchronize = false;
  int synchronizeAttempts = 0;

  @override
  void synchronize(CubeState state) {
    synchronizeAttempts++;
    if (failSynchronize) {
      throw StateError('Injected persistent restore failure');
    }
    this.state = state;
    synchronized.add(state);
  }

  @override
  void previewTurn(CubeState before, CubeMove move, double angleRadians) {
    if (failNextPreview) {
      failNextPreview = false;
      throw StateError('Injected transient renderer failure');
    }
    samples.add(_Sample(before, move, angleRadians));
  }

  @override
  bool matches(CubeState state) {
    if (failNextMatch) {
      failNextMatch = false;
      return false;
    }
    return this.state == state;
  }
}

class _Sample {
  const _Sample(this.before, this.move, this.angle);

  final CubeState before;
  final CubeMove move;
  final double angle;
}
