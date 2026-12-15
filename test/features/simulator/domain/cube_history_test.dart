import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_move.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_history.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_scrambler.dart';

void main() {
  const engine = CubeEngine();
  final right = CubeMove(CubeFace.right);
  final upPrime = CubeMove(CubeFace.up, 3);
  final frontDouble = CubeMove(CubeFace.front, 2);

  test('an initial position is validated and kept outside the undo stack', () {
    final setup = engine.applySequence(CubeState.solved(), [upPrime, right]);
    final history = CubeHistory.fromState(setup);
    expect(history.state, same(setup));
    expect(history.moves, isEmpty);
    expect(history.undoMove, isNull);
    expect(history.redoMove, isNull);
    final practice = history.apply(frontDouble);
    expect(practice.moves, [frontDouble]);
    expect(practice.undo().undo().state, setup);
    expect(practice.reset().state, CubeState.solved());
  });

  test('a physically impossible initial state is rejected', () {
    final solved = CubeState.solved();
    final rotated = engine.apply(solved, right);
    final onlyCenters = CubeState([
      for (final cubie in solved.cubies)
        if (cubie.worldStickers.length == 1)
          rotated.cubieById(cubie.id)
        else
          cubie,
    ]);
    expect(() => CubeHistory.fromState(onlyCenters), throwsArgumentError);
  });

  test('empty history tolerates undo and redo', () {
    final history = CubeHistory().undo().redo();
    expect(history.state, CubeState.solved());
    expect(history.moves, isEmpty);
    expect(history.undoMove, isNull);
    expect(history.redoMove, isNull);
    expect(history.redoCount, 0);
  });

  test('snapshots own their moves and preserve prior states', () {
    final initial = CubeHistory();
    final first = initial.apply(right);
    final sequence = [upPrime, frontDouble];
    final complete = first.applySequence(sequence);
    sequence.clear();
    expect(initial.state, CubeState.solved());
    expect(initial.moves, isEmpty);
    expect(first.state, engine.apply(CubeState.solved(), right));
    expect(first.moves, [right]);
    expect(complete.moves, [right, upPrime, frontDouble]);
    expect(complete.notation, "R U' F2");
    expect(complete.undo().notation, "R U'");
    expect(complete.state, engine.applySequence(initial.state, complete.moves));
    expect(() => complete.moves.clear(), throwsUnsupportedError);
    expect(() => complete.moves[0] = upPrime, throwsUnsupportedError);
  });

  test('undo uses inverses and redo replays the original order', () {
    final sequence = [right, upPrime, frontDouble];
    final complete = CubeHistory().applySequence(sequence);
    var history = complete;
    for (final (index, move) in sequence.reversed.indexed) {
      expect(history.undoMove, move.inverse);
      final expected = engine.apply(history.state, move.inverse);
      history = history.undo();
      expect(history.state, expected);
      expect(history.redoMove, move);
      expect(history.redoCount, index + 1);
      expect(
        history.moves,
        orderedEquals(sequence.take(sequence.length - index - 1)),
      );
    }
    expect(history.state, CubeState.solved());
    expect(history.moves, isEmpty);
    expect(history.undo().redoCount, sequence.length);
    for (final (index, move) in sequence.indexed) {
      expect(history.redoMove, move);
      final expected = engine.apply(history.state, move);
      history = history.redo();
      expect(history.state, expected);
      expect(history.moves, orderedEquals(sequence.take(index + 1)));
    }
    expect(history.moves, sequence);
    expect(history.state, complete.state);
    expect(history.redoCount, 0);
    expect(history.redoMove, isNull);
    expect(history.redo().state, complete.state);
  });

  test('branching clears only the new snapshot’s redo path', () {
    final original = CubeHistory().applySequence([right, upPrime, frontDouble]);
    final fork = original.undo().undo();
    final branch = fork.apply(right.inverse);
    expect(branch.state, CubeState.solved());
    expect(branch.moves, [right, right.inverse]);
    expect(branch.redoMove, isNull);
    expect(branch.redoCount, 0);
    expect(branch.redo().moves, branch.moves);
    expect(fork.moves, [right]);
    expect(fork.redoCount, 2);
    expect(fork.redo().redo().state, original.state);
  });

  test('a seeded scramble can be undone one turn at a time', () {
    final scramble = const CubeScrambler().scramble(random: Random(37));
    var history = CubeHistory().applySequence(scramble.moves);
    expect(history.state, scramble.state);
    for (final move in scramble.moves.reversed) {
      expect(history.undoMove, move.inverse);
      history = history.undo();
    }
    expect(history.state, CubeState.solved());
    expect(history.moves, isEmpty);
    expect(history.redoCount, scramble.moves.length);
  });

  test('reset clears both histories and leaves the old snapshot usable', () {
    final prior = CubeHistory().applySequence([
      right,
      upPrime,
      frontDouble,
    ]).undo();
    final reset = prior.reset();
    expect(reset.state, CubeState.solved());
    expect(reset.moves, isEmpty);
    expect(reset.undoMove, isNull);
    expect(reset.redoMove, isNull);
    expect(reset.redoCount, 0);
    expect(prior.moves, [right, upPrime]);
    expect(prior.redoMove, frontDouble);
    expect(prior.state, engine.applySequence(reset.state, [right, upPrime]));
  });
}
