import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/theme/app_theme.dart';
import '../../app/widgets/studio_widgets.dart';
import 'settings_cubit.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const StudioBar('Settings'),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Studio.inset,
              0,
              Studio.inset,
              32,
            ),
            child: BlocBuilder<SettingsCubit, StudioSettings>(
              builder: (context, settings) {
                final preferences = context.read<SettingsCubit>();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Section('Appearance', [
                      Padding(
                        padding: const EdgeInsets.all(Studio.small),
                        child: LayoutBuilder(
                          builder: (context, bounds) => Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final (mode, label, icon) in [
                                (
                                  ThemeMode.dark,
                                  'Dark',
                                  Icons.dark_mode_outlined,
                                ),
                                (
                                  ThemeMode.light,
                                  'Light',
                                  Icons.light_mode_outlined,
                                ),
                                (
                                  ThemeMode.system,
                                  'System',
                                  Icons.brightness_auto_outlined,
                                ),
                              ])
                                Semantics(
                                  selected: mode == settings.themeMode,
                                  child: TextButton(
                                    key: ValueKey('theme_${mode.name}'),
                                    onPressed: () => preferences.update(
                                      settings.copyWith(themeMode: mode),
                                    ),
                                    style: TextButton.styleFrom(
                                      minimumSize: Size(
                                        (bounds.maxWidth - 8) / 3,
                                        64,
                                      ),
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: Studio.control,
                                      ),
                                      foregroundColor:
                                          mode == settings.themeMode
                                          ? context.colors.primary
                                          : context.colors.onSurfaceVariant,
                                      backgroundColor:
                                          mode == settings.themeMode
                                          ? context.colors.primary.withValues(
                                              alpha: .12,
                                            )
                                          : null,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      spacing: 5,
                                      children: [Icon(icon), Text(label)],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ]),
                    _Section('Cube controls', [
                      _ScaleSlider(
                        'Camera sensitivity',
                        settings.sensitivity,
                        (value) => preferences.update(
                          settings.copyWith(sensitivity: value),
                        ),
                      ),
                      _ScaleSlider(
                        'Animation speed',
                        settings.speed,
                        (value) =>
                            preferences.update(settings.copyWith(speed: value)),
                      ),
                      SwitchListTile(
                        key: const ValueKey('direct_drag'),
                        title: const Text('Direct drag'),
                        subtitle: const Text(
                          'Drag an outer row or column to turn it.',
                        ),
                        value: settings.directDrag,
                        onChanged: (value) => preferences.update(
                          settings.copyWith(
                            directDrag: value,
                            manualControls: !value || settings.manualControls,
                          ),
                        ),
                      ),
                      SwitchListTile(
                        key: const ValueKey('manual_controls'),
                        title: const Text('Manual moves'),
                        subtitle: Text(
                          settings.directDrag
                              ? 'Show the face controls panel.'
                              : 'Needed when direct drag is off.',
                        ),
                        value: settings.manualControls || !settings.directDrag,
                        onChanged: settings.directDrag
                            ? (value) => preferences.update(
                                settings.copyWith(manualControls: value),
                              )
                            : null,
                      ),
                    ]),
                    _Section('Feedback', [
                      SwitchListTile(
                        key: const ValueKey('sound'),
                        secondary: const Icon(Icons.volume_up_outlined),
                        title: const Text('Sound effects'),
                        value: settings.sound,
                        onChanged: (value) =>
                            preferences.update(settings.copyWith(sound: value)),
                      ),
                      SwitchListTile(
                        key: const ValueKey('haptics'),
                        secondary: const Icon(Icons.vibration_rounded),
                        title: const Text('Haptic feedback'),
                        value: settings.haptics,
                        onChanged: (value) => preferences.update(
                          settings.copyWith(haptics: value),
                        ),
                      ),
                    ]),
                    _Section('Application', [
                      FutureBuilder<PackageInfo>(
                        future: _info,
                        builder: (context, snapshot) {
                          final info = snapshot.data;
                          final version = info == null
                              ? null
                              : '${info.version} (${info.buildNumber})';
                          return ListTile(
                            leading: const Icon(Icons.info_outline_rounded),
                            title: const Text('About Rubik Studio'),
                            subtitle: Text(
                              version == null
                                  ? '3D cube simulator'
                                  : 'Version $version',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => showAboutDialog(
                              context: context,
                              applicationName: 'Rubik Studio',
                              applicationVersion: version,
                              children: [
                                const Text(
                                  'Practice twists on a 3D cube. Scramble to start a timed solve. Your preferences and progress stay on this device.',
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.restore_rounded),
                        title: const Text('Reset preferences'),
                        subtitle: const Text('Keeps your progress.'),
                        onTap: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Reset preferences?'),
                              content: const Text(
                                'Restore the original appearance, controls and feedback settings.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Reset'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true) await preferences.reset();
                        },
                      ),
                    ]),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 0, 10),
        child: Text(title, style: context.type.titleMedium),
      ),
      Card(child: Column(children: children)),
    ],
  );
}

class _ScaleSlider extends StatelessWidget {
  const _ScaleSlider(this.label, this.value, this.onChanged);
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      Studio.inset,
      Studio.inset,
      Studio.inset,
      0,
    ),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: context.type.titleSmall)),
            Text(
              '${value.toStringAsFixed(2)}×',
              style: context.type.labelLarge?.copyWith(
                color: context.colors.secondary,
                fontFeatures: Studio.numbers,
              ),
            ),
          ],
        ),
        Semantics(
          label: label,
          child: Slider(
            key: ValueKey(label),
            min: .5,
            max: 2,
            divisions: 6,
            value: value,
            onChanged: onChanged,
          ),
        ),
      ],
    ),
  );
}
