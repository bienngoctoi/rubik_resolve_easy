import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_orientation.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cubie_state.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_engine.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_scrambler.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_solver.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_state_codec.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/services/cube_validator.dart';

void main() {
  const codec = CubeStateCodec();
  const engine = CubeEngine();
  const validator = CubeValidator();
  final solved = CubeState.solved();
  final solvedJson = codec.encode(solved);

  List<Map<String, dynamic>> entries(String source) =>
      (jsonDecode(source)['cubies'] as List).cast<Map<String, dynamic>>();

  String snapshot(List<Object?> cubies) =>
      jsonEncode({'version': 1, 'cubies': cubies});

  test('solved snapshot preserves stable IDs and exact home bases', () {
    final restored = codec.decode(solvedJson);
    expect(restored, solved);
    expect(restored.hashCode, solved.hashCode);
    expect(codec.encode(restored), solvedJson);
    expect(entries(solvedJson).first, {
      'id': 'cubie_-1_-1_-1',
      'position': [-1, -1, -1],
      'orientation': [1, 0, 0, 0, 1, 0, 0, 0, 1],
    });
  });

  test('seeded scrambles restore all stickers and can be reversed', () {
    for (var seed = 0; seed < 32; seed++) {
      final scramble = const CubeScrambler().scramble(random: Random(seed));
      final source = codec.encode(scramble.state);
      final restored = codec.decode(source);
      expect(restored, scramble.state, reason: 'seed $seed');
      expect(codec.encode(restored), source);
      for (final cubie in scramble.state.cubies) {
        expect(restored.cubieById(cubie.id).worldStickers, cubie.worldStickers);
      }
      expect(
        engine.applySequence(restored, engine.inverseSequence(scramble.moves)),
        solved,
      );
    }
  });

  test(
    'cubie and object field order do not affect equality or canonical output',
    () {
      final state = const CubeScrambler().scramble(random: Random(123)).state;
      final source = codec.encode(state);
      final reordered = jsonEncode({
        'cubies': [
          for (final piece in entries(source).reversed)
            Map.fromEntries(piece.entries.toList().reversed),
        ],
        'version': 1,
      });
      expect(reordered, isNot(source));
      final restored = codec.decode(reordered);
      expect(restored, state);
      expect(restored.hashCode, state.hashCode);
      expect(codec.encode(restored), source);
      expect(codec.encode(CubeState(state.cubies.reversed)), source);
    },
  );

  test('exact snapshots preserve center spin hidden by color facelets', () {
    final pieces = entries(solvedJson);
    pieces.singleWhere((piece) => piece['id'] == 'cubie_0_1_0')['orientation'] =
        [-1, 0, 0, 0, 1, 0, 0, 0, -1];
    final state = codec.decode(snapshot(pieces));
    expect(state.isSolved, isTrue);
    expect(state, isNot(solved));
    expect(
      validator.requireValid(state).toFacelets(),
      validator.requireValid(solved).toFacelets(),
    );
    expect(codec.encode(state), isNot(solvedJson));
    expect(codec.decode(codec.encode(state)), state);
  });

  test(
    'rejects bad JSON, unknown versions, extra fields and missing or duplicate cubies',
    () {
      final pieces = entries(solvedJson);
      for (final source in [
        '{',
        'null',
        '[]',
        '{}',
        jsonEncode({'version': 2, 'cubies': pieces}),
        jsonEncode({'version': 1.5, 'cubies': pieces}),
        jsonEncode({'version': 1, 'cubies': pieces, 'extra': true}),
        snapshot(pieces.sublist(1)),
        snapshot([pieces.first, ...pieces.skip(2), pieces.first]),
        snapshot([null, ...pieces.skip(1)]),
      ]) {
        expect(() => codec.decode(source), throwsFormatException);
      }
    },
  );

  test(
    'rejects malformed, nonintegral, reflected, inward and impossible poses',
    () {
      for (final changes in <Map<String, Object?>>[
        {'id': 'unknown'},
        {
          'stickers': ['red', 'green'],
        },
        {'position': null},
        {
          'position': [0, 1],
        },
        {
          'position': [0, '1', 1],
        },
        {
          'position': [0, 1, 0.5],
        },
        {
          'position': [0, 1, 2],
        },
        {
          'position': [0, 0, 0],
        },
        {
          'position': [0, 1, -1],
        },
        {
          'position': [1, 1, 1],
        },
        {
          'orientation': [1, 0, 0],
        },
        {
          'orientation': [1, 0, 0, 0, true, 0, 0, 0, 1],
        },
        {
          'orientation': [-1, 0, 0, 0, 1, 0, 0, 0, 1],
        },
        {
          'orientation': [-1, 0, 0, 0, 0, 1, 0, 1, 0],
        },
      ]) {
        final pieces = entries(solvedJson);
        pieces
            .singleWhere((piece) => piece['id'] == 'cubie_0_1_1')
            .addAll(changes);
        expect(
          () => codec.decode(snapshot(pieces)),
          throwsFormatException,
          reason: changes.toString(),
        );
      }
    },
  );

  test('a single flipped edge cannot be exported or sent to a solver', () {
    final invalid = CubeState([
      for (final cubie in solved.cubies)
        if (cubie.id == 'cubie_0_1_1')
          CubieState(
            definition: cubie.definition,
            position: cubie.position,
            orientation: CubeOrientation([-1, 0, 0, 0, 0, 1, 0, 1, 0]),
          )
        else
          cubie,
    ]);
    expect(() => validator.requireValid(invalid), throwsArgumentError);
    expect(() => codec.encode(invalid), throwsArgumentError);
  });
}
