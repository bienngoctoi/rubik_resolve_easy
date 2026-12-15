import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math.dart' as vm;

/// CPU geometry, kept separate from GPU allocation so topology can be tested.
class RoundedMeshData {
  RoundedMeshData(List<double> positions, List<double> normals, this.indices)
    : positions = Float32List.fromList(positions),
      normals = Float32List.fromList(normals);

  final Float32List positions;
  final Float32List normals;
  final List<int> indices;
}

/// Six gridded faces projected onto a rounded box. The central face remains
/// planar while shared edge/corner positions and normals join continuously.
RoundedMeshData roundedBoxData({required double size, required double radius}) {
  if (size <= 0 || radius <= 0 || radius >= size / 2) {
    throw ArgumentError('A rounded box requires 0 < radius < size / 2.');
  }
  final half = size / 2;
  final inner = half - radius;
  final samples = <double>[
    -half,
    -inner - radius * 2 / 3,
    -inner - radius / 3,
    -inner,
    inner,
    inner + radius / 3,
    inner + radius * 2 / 3,
    half,
  ];
  final positions = <double>[];
  final normals = <double>[];
  final indices = <int>[];
  final faces = <(vm.Vector3, vm.Vector3, vm.Vector3)>[
    (vm.Vector3(0, 0, 1), vm.Vector3(1, 0, 0), vm.Vector3(0, 1, 0)),
    (vm.Vector3(0, 0, -1), vm.Vector3(-1, 0, 0), vm.Vector3(0, 1, 0)),
    (vm.Vector3(1, 0, 0), vm.Vector3(0, 0, -1), vm.Vector3(0, 1, 0)),
    (vm.Vector3(-1, 0, 0), vm.Vector3(0, 0, 1), vm.Vector3(0, 1, 0)),
    (vm.Vector3(0, 1, 0), vm.Vector3(1, 0, 0), vm.Vector3(0, 0, -1)),
    (vm.Vector3(0, -1, 0), vm.Vector3(1, 0, 0), vm.Vector3(0, 0, 1)),
  ];
  for (final (normal, u, v) in faces) {
    final base = positions.length ~/ 3;
    for (final y in samples) {
      for (final x in samples) {
        final point = normal * half + u * x + v * y;
        final core = vm.Vector3(
          point.x.clamp(-inner, inner),
          point.y.clamp(-inner, inner),
          point.z.clamp(-inner, inner),
        );
        final outward = (point - core).normalized();
        final rounded = core + outward * radius;
        positions.addAll([rounded.x, rounded.y, rounded.z]);
        normals.addAll([outward.x, outward.y, outward.z]);
      }
    }
    final stride = samples.length;
    for (var y = 0; y < stride - 1; y++) {
      for (var x = 0; x < stride - 1; x++) {
        final a = base + y * stride + x;
        final b = a + 1;
        final c = a + stride;
        final d = c + 1;
        // Flutter Scene's built-in geometry uses clockwise exterior faces.
        indices.addAll([a, c, b, b, c, d]);
      }
    }
  }
  return RoundedMeshData(positions, normals, indices);
}

/// A closed, extruded rounded rectangle with a small curved edge bevel.
/// Local +Z is the sticker face; corners are rounded independently of depth.
RoundedMeshData roundedStickerData({
  double width = 0.83,
  double height = 0.83,
  double depth = 0.028,
  double radius = 0.075,
  double bevel = 0.005,
  int cornerSegments = 6,
}) {
  if (width <= 0 ||
      height <= 0 ||
      depth <= 0 ||
      radius <= bevel ||
      radius > math.min(width, height) / 2 ||
      bevel <= 0 ||
      bevel >= depth / 2 ||
      cornerSegments < 2) {
    throw ArgumentError('Invalid rounded sticker dimensions.');
  }
  final positions = <double>[];
  final normals = <double>[];
  final indices = <int>[];
  final outline = <(double, double, double, double)>[];
  for (var corner = 0; corner < 4; corner++) {
    final cx = (corner == 0 || corner == 3 ? 1 : -1) * (width / 2 - radius);
    final cy = (corner < 2 ? 1 : -1) * (height / 2 - radius);
    for (var i = 0; i <= cornerSegments; i++) {
      final angle = (corner + i / cornerSegments) * math.pi / 2;
      outline.add((cx, cy, math.cos(angle), math.sin(angle)));
    }
  }
  final count = outline.length;
  // Travel from the front face, over the bevel, down the sides, to the back.
  final rings = <(double, double, double, double)>[];
  for (var i = 0; i <= 2; i++) {
    final angle = i * math.pi / 4;
    rings.add((
      radius - bevel + bevel * math.sin(angle),
      depth / 2 - bevel + bevel * math.cos(angle),
      math.sin(angle),
      math.cos(angle),
    ));
  }
  for (var i = 2; i >= 0; i--) {
    final angle = i * math.pi / 4;
    rings.add((
      radius - bevel + bevel * math.sin(angle),
      -depth / 2 + bevel - bevel * math.cos(angle),
      math.sin(angle),
      -math.cos(angle),
    ));
  }
  for (final (r, z, radialNormal, zNormal) in rings) {
    for (final (cx, cy, nx, ny) in outline) {
      positions.addAll([cx + nx * r, cy + ny * r, z]);
      normals.addAll([nx * radialNormal, ny * radialNormal, zNormal]);
    }
  }
  for (var ring = 0; ring < rings.length - 1; ring++) {
    for (var i = 0; i < count; i++) {
      final next = (i + 1) % count;
      final a = ring * count + i;
      final b = ring * count + next;
      final c = a + count;
      final d = b + count;
      indices.addAll([a, b, c, b, d, c]);
    }
  }
  final front = positions.length ~/ 3;
  positions.addAll([0, 0, depth / 2, 0, 0, -depth / 2]);
  normals.addAll([0, 0, 1, 0, 0, -1]);
  final lastRing = (rings.length - 1) * count;
  for (var i = 0; i < count; i++) {
    final next = (i + 1) % count;
    indices.addAll([front, next, i]);
    indices.addAll([front + 1, lastRing + i, lastRing + next]);
  }
  return RoundedMeshData(positions, normals, indices);
}
