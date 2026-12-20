import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'l10n/app_language.dart';
import 'services/ble/scale_controller.dart';
import 'services/shot_repository.dart';
import 'state/brew_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  final prefs = await SharedPreferences.getInstance();

  final scale = ScaleController(prefs: prefs)..init();
  final repository = ShotRepository(prefs);
  await repository.load();
  final brew = BrewController(
    scale: scale,
    repository: repository,
    prefs: prefs,
  );
  final locale = LocaleController(prefs);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ScaleController>.value(value: scale),
        ChangeNotifierProvider<ShotRepository>.value(value: repository),
        ChangeNotifierProvider<BrewController>.value(value: brew),
      ],
      child: LocaleScope(
        controller: locale,
        child: const CremaApp(),
      ),
    ),
  );
  unawaited(scale.autoConnectBound());
}
