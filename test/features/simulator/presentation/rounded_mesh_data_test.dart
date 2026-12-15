import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/rounded_mesh_data.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  for (final entry in {
    'body': roundedBoxData(size: 0.95, radius: 0.065),
    'sticker': roundedStickerData(),
  }.entries) {
    test(
      '${entry.key} mesh has finite normals and exterior clockwise faces',
      () {
        final data = entry.value;
        expect(data.positions.length, data.normals.length);
        expect(data.indices.length % 3, 0);
        for (var i = 0; i < data.positions.length; i += 3) {
          final normal = vm.Vector3(
            data.normals[i],
            data.normals[i + 1],
            data.normals[i + 2],
          );
          expect(normal.length, closeTo(1, 0.00001));
          expect(data.positions[i].isFinite, isTrue);
        }
        vm.Vector3 point(int index) => vm.Vector3(
          data.positions[index * 3],
          data.positions[index * 3 + 1],
          data.positions[index * 3 + 2],
        );
        for (var i = 0; i < data.indices.length; i += 3) {
          final a = point(data.indices[i]);
          final b = point(data.indices[i + 1]);
          final c = point(data.indices[i + 2]);
          final cross = (b - a).cross(c - a);
          final center = (a + b + c) / 3;
          expect(cross.length, greaterThan(1e-9));
          expect(cross.dot(center), lessThan(0));
        }
      },
    );
  }

  test('Rounded bodies retain exact bounds and sticker has real depth', () {
    final body = roundedBoxData(size: 0.95, radius: 0.065);
    expect(body.positions.reduce(math.max), closeTo(0.475, 1e-6));
    expect(body.positions.reduce(math.min), closeTo(-0.475, 1e-6));
    final sticker = roundedStickerData();
    final z = [
      for (var i = 2; i < sticker.positions.length; i += 3)
        sticker.positions[i],
    ];
    expect(z.reduce(math.max) - z.reduce(math.min), closeTo(0.028, 1e-6));
  });
}
