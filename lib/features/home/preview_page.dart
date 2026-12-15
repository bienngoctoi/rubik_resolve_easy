import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../app/widgets/studio_widgets.dart';

enum Preview {
  learn(
    'Learn',
    'Solve the cube step by step.',
    Icons.school_outlined,
    Routes.learn,
  ),
  scan(
    'Scan & Solve',
    'Scan a real cube to find its solution.',
    Icons.center_focus_strong_rounded,
    Routes.scan,
  );

  const Preview(this.title, this.description, this.icon, this.route);
  final String title;
  final String description;
  final IconData icon;
  final String route;

  Color color(BuildContext context) =>
      this == learn ? context.colors.secondary : context.colors.tertiary;
}

class PreviewPage extends StatelessWidget {
  const PreviewPage({required this.feature, super.key});
  final Preview feature;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: StudioBar(feature.title),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Studio.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TintedIcon(feature.icon, feature.color(context), size: 88),
              const SizedBox(height: 24),
              Text(
                'Coming soon',
                style: context.type.headlineLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Studio.small),
              Text(feature.description, textAlign: TextAlign.center),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () =>
                    Navigator.pushReplacementNamed(context, Routes.simulator),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Open Simulator'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
