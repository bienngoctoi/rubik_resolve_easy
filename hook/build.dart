import 'package:flutter_scene/build_hooks.dart';
import 'package:hooks/hooks.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    // Flutter Scene 0.16 uses .model assets. Procedural cubies need no files;
    // add source .glb paths here when importing models (see README.md).
    const modelPaths = <String>[];
    if (modelPaths.isNotEmpty) {
      buildModels(buildInput: input, inputFilePaths: modelPaths);
      output.dependencies.addAll(modelPaths.map(input.packageRoot.resolve));
    }

    // Compile optional .fmat files under materials/ as regular Flutter assets.
    // Stable Flutter does not support the experimental Dart Data Assets mode.
    await buildMaterials(
      buildInput: input,
      buildOutput: output,
      assetMode: MaterialAssetMode.legacyOnly,
    );
  });
}
