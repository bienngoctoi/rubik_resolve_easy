import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme/app_theme.dart';

class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Settings',
    onPressed: () => Navigator.pushNamed(context, Routes.settings),
    icon: const Icon(Icons.settings_outlined),
  );
}

class StudioBar extends StatelessWidget implements PreferredSizeWidget {
  const StudioBar(this.title, {super.key, this.settings = false});

  final String title;
  final bool settings;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) => AppBar(
    leadingWidth: 64,
    leading: const Padding(
      padding: EdgeInsets.only(left: Studio.inset),
      child: Center(child: BackButton()),
    ),
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    actions: settings ? const [SettingsButton()] : null,
  );
}

class TintedIcon extends StatelessWidget {
  const TintedIcon(this.icon, this.tint, {super.key, this.size = 44});

  final IconData icon;
  final Color tint;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tint.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(size * .32),
    ),
    child: Icon(icon, color: tint, size: size * .56),
  );
}

String formatTime(Duration value) {
  final minutes = value.inMinutes.toString().padLeft(2, '0');
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  final tenths = value.inMilliseconds.remainder(1000) ~/ 100;
  return '$minutes:$seconds.$tenths';
}
