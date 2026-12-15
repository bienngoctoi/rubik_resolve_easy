// A real rendering probe, separate from the application and cube simulator.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart' as scene;
import 'package:rubik_resolve_easy/features/simulator/presentation/rendering/scene_support.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() => runApp(const _SmokeApp());

class _SmokeApp extends StatefulWidget {
  const _SmokeApp();

  @override
  State<_SmokeApp> createState() => _SmokeAppState();
}

class _SmokeAppState extends State<_SmokeApp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbit;
  late final Future<scene.Scene> _world;
  scene.Scene? _loadedWorld;

  @override
  void initState() {
    super.initState();
    _orbit = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _world = _initialize();
  }

  Future<scene.Scene> _initialize() async {
    if (!await supportsFlutterScene()) {
      throw UnsupportedError('This GPU test requires Vulkan on Android.');
    }
    await scene.Scene.initializeStaticResources().timeout(
      const Duration(seconds: 20),
    );
    final world = scene.Scene();
    world.add(
      scene.Node(
        mesh: scene.Mesh(
          scene.CuboidGeometry(vm.Vector3(1.4, 0.8, 1)),
          scene.PhysicallyBasedMaterial()
            ..baseColorFactor = vm.Vector4(1, 0.05, 0.02, 1)
            ..metallicFactor = 0
            ..roughnessFactor = 0.4,
        ),
      ),
    );
    if (mounted) {
      _loadedWorld = world;
      _orbit.repeat();
    } else {
      world.removeAll();
    }
    return world;
  }

  @override
  void dispose() {
    _orbit.dispose();
    _loadedWorld?.removeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        appBar: AppBar(title: const Text('Flutter Scene GPU smoke test')),
        body: FutureBuilder<scene.Scene>(
          future: _world,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: SelectableText(
                  'Scene initialization: ${snapshot.error}',
                ),
              );
            }
            final world = snapshot.data;
            if (world == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return RepaintBoundary(
              child: CustomPaint(
                painter: _ScenePainter(world, _orbit),
                child: const SizedBox.expand(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.world, this.orbit) : super(repaint: orbit);

  final scene.Scene world;
  final AnimationController orbit;
  final scene.PerspectiveCamera camera = scene.PerspectiveCamera(
    target: vm.Vector3.zero(),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final angle = orbit.value * math.pi * 2;
    camera.position = vm.Vector3(4 * math.sin(angle), 2, -4 * math.cos(angle));
    world.render(camera, canvas, viewport: Offset.zero & size);
  }

  @override
  bool shouldRepaint(covariant _ScenePainter oldDelegate) =>
      oldDelegate.world != world || oldDelegate.orbit != orbit;
}
