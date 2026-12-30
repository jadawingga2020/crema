import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'l10n/app_language.dart';
import 'services/app_update.dart';
import 'services/ble/scale_controller.dart';
import 'services/ble/scale_ownership.dart';
import 'services/recipe_repository.dart';
import 'services/shot_repository.dart';
import 'services/voice_assistant.dart';
import 'state/brew_controller.dart';
import 'state/recipe_weighing_controller.dart';
import 'state/update_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  final prefs = await SharedPreferences.getInstance();

  final scale = ScaleController(prefs: prefs)..init();
  final ownership = ScaleOwnershipCoordinator();
  final repository = ShotRepository(prefs);
  await repository.load();
  final recipeRepository = RecipeRepository(prefs);
  await recipeRepository.load();
  final voice = VoiceAssistant(prefs: prefs);
  final brew = BrewController(
    scale: scale,
    repository: repository,
    prefs: prefs,
    voice: voice,
    ownership: ownership,
  );
  final recipeWeighing = RecipeWeighingController(
    scale: scale,
    repository: recipeRepository,
    ownership: ownership,
    voice: voice,
  );
  final locale = LocaleController(prefs);

  var currentVersion = '1.30.0';
  var currentBuild = 32;
  try {
    final packageInfo = await PackageInfo.fromPlatform();
    currentVersion = packageInfo.version;
    currentBuild = int.tryParse(packageInfo.buildNumber) ?? currentBuild;
  } catch (_) {
    // Keep the pubspec version as a fallback if platform info is unavailable.
  }
  final updates = UpdateController(
    service: AppUpdateService(),
    platform: MethodChannelUpdatePlatform(),
    currentVersion: currentVersion,
    currentBuildNumber: currentBuild,
    prefs: prefs,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ScaleController>.value(value: scale),
        ChangeNotifierProvider<ScaleOwnershipCoordinator>.value(
          value: ownership,
        ),
        ChangeNotifierProvider<ShotRepository>.value(value: repository),
        ChangeNotifierProvider<RecipeRepository>.value(
          value: recipeRepository,
        ),
        ChangeNotifierProvider<VoiceAssistant>.value(value: voice),
        ChangeNotifierProvider<BrewController>.value(value: brew),
        ChangeNotifierProvider<RecipeWeighingController>.value(
          value: recipeWeighing,
        ),
        ChangeNotifierProvider<UpdateController>.value(value: updates),
      ],
      child: LocaleScope(
        controller: locale,
        child: const CremaApp(),
      ),
    ),
  );
  unawaited(scale.autoConnectBound());
  unawaited(updates.checkForUpdate(silent: true, ignoreCache: true));
}
