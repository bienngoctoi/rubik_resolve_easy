import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_color.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_face.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cube_layout.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/cubie_definition.dart';
import 'package:rubik_resolve_easy/features/simulator/domain/models/grid_position.dart';

void main() {
  test('solved layout contains the complete visible 3x3 structure', () {
    final cubies = CubeLayout.solved().cubies;
    expect(cubies, hasLength(26));
    expect(cubies.map((cubie) => cubie.id).toSet(), hasLength(26));
    expect(cubies.map((cubie) => cubie.position).toSet(), hasLength(26));
    expect(cubies.where((cubie) => cubie.position.isCore), isEmpty);
    expect(
      cubies.where((cubie) => cubie.kind == CubieKind.corner),
      hasLength(8),
    );
    expect(
      cubies.where((cubie) => cubie.kind == CubieKind.edge),
      hasLength(12),
    );
    expect(
      cubies.where((cubie) => cubie.kind == CubieKind.center),
      hasLength(6),
    );
  });

  test('each face exposes nine correctly oriented stickers', () {
    final cubies = CubeLayout.solved().cubies;
    var stickerCount = 0;
    const expectedColors = {
      CubeFace.up: CubeColor.white,
      CubeFace.down: CubeColor.yellow,
      CubeFace.right: CubeColor.red,
      CubeFace.left: CubeColor.orange,
      CubeFace.front: CubeColor.green,
      CubeFace.back: CubeColor.blue,
    };
    for (final face in CubeFace.values) {
      final visible = cubies.where((cubie) => cubie.stickers.containsKey(face));
      expect(visible, hasLength(9), reason: face.name);
      for (final cubie in visible) {
        final p = cubie.position;
        expect(cubie.stickers[face], expectedColors[face]);
        expect(
          p.x * face.normalX + p.y * face.normalY + p.z * face.normalZ,
          1,
          reason: 'The sticker must face outwards at the surface.',
        );
        stickerCount++;
      }
    }
    expect(stickerCount, 54);
    for (final color in CubeColor.values) {
      expect(
        cubies
            .expand((cubie) => cubie.stickers.values)
            .where((c) => c == color),
        hasLength(9),
      );
    }
  });

  test('layout and stickers cannot be changed by renderer clients', () {
    final layout = CubeLayout.solved();
    expect(() => layout.cubies.clear(), throwsUnsupportedError);
    expect(() => layout.cubies.first.stickers.clear(), throwsUnsupportedError);
  });

  test('grid coordinates enforce the exact discrete range', () {
    expect(GridPosition(1, -1, 0), GridPosition(1, -1, 0));
    expect(GridPosition(1, -1, 0).hashCode, GridPosition(1, -1, 0).hashCode);
    expect(() => GridPosition(2, 0, 0), throwsRangeError);
    expect(() => GridPosition(0, -2, 0), throwsRangeError);
    expect(() => GridPosition(0, 0, 2), throwsRangeError);
  });
}
