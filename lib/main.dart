import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/di/injection.dart';
import 'features/settings/settings_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferencesAsync? storage;
  try {
    storage = SharedPreferencesAsync();
  } on StateError catch (error) {
    debugPrint('Local preferences unavailable: $error');
  }
  configureDependencies(storage: storage);
  await GetIt.instance<SettingsCubit>().load();
  runApp(const RubikApp());
}
