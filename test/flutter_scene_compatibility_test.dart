import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' as scene;
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Importing scene.dart compiles the native renderer against the SDK's GPU
  // API. This failed with 0.17 and 0.20 on Flutter 3.44 stable.
  test('renderer shader bundle and lighting assets are packaged', () async {
    for (final path in [
      'packages/flutter_scene/build/shaderbundles/base.shaderbundle',
      'packages/flutter_scene/assets/ibl_brdf_lut.png',
    ]) {
      final bytes = await rootBundle.load(path);
      expect(bytes.lengthInBytes, greaterThan(0), reason: path);
    }
  });

  test('cubie nodes preserve local poses through parenting', () {
    final cube = scene.Node();
    final pose = vm.Matrix4.translationValues(1, -1, 0);
    final cubie = scene.Node(localTransform: pose);

    cube.add(cubie);
    expect(cubie.localTransform.getTranslation(), vm.Vector3(1, -1, 0));
    cube.remove(cubie);
    cube.add(cubie);
    expect(cubie.localTransform, pose);
  });
}
