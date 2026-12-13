import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'package:workmanager/workmanager.dart';

import 'core/notifications/polling.dart';
import 'core/settings/settings_controller.dart';
import 'core/utils/app_version.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final settings = SettingsController();
  await settings.load();
  await loadAppVersion();

  try {
    await Workmanager().initialize(
      notificationCallbackDispatcher,
    );
  } on Object {
    // Background polling is optional and must never block startup.
  }

  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          settings.isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness:
          settings.isLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          settings.isLight ? Brightness.dark : Brightness.light,
    ),
  );
  runApp(RemmyApp(settings: settings));
}
