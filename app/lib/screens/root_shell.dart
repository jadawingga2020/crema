import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/localization.dart';
import '../screens/brew_screen.dart';
import '../screens/history_screen.dart';
import '../screens/recipe_scale_home_screen.dart';
import '../screens/settings_screen.dart';
import '../state/brew_controller.dart';
import '../state/recipe_weighing_controller.dart';
import '../state/update_controller.dart';
import '../widgets/app_background.dart';
import '../widgets/crema_nav_bar.dart';
import '../widgets/update_dialog.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> with WidgetsBindingObserver {
  int _index = 0;
  String? _promptedVersion;
  bool _updateDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final update = context.read<UpdateController?>();
      if (update != null && !update.isBusy) {
        update.checkForUpdate(silent: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final brewActive = context.select<BrewController, bool>(
      (brew) =>
          brew.isArmed ||
          brew.isCountingDown ||
          brew.isPreInfusing ||
          brew.isExtracting,
    );
    final recipeActive = context.select<RecipeWeighingController?, bool>(
      (ctrl) => ctrl?.isActive ?? false,
    );
    final navLocked = brewActive || recipeActive;
    final hasRecipeScale =
        context.watch<RecipeWeighingController?>() != null;
    final promptVersion = context.select<UpdateController?, String?>((update) {
      if (update == null || !update.shouldAutoPrompt) return null;
      return update.availableUpdate?.versionLabel;
    });
    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    if (promptVersion != null &&
        !navLocked &&
        isCurrentRoute &&
        !_updateDialogOpen &&
        _promptedVersion != promptVersion) {
      _promptedVersion = promptVersion;
      _updateDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _updateDialogOpen = false;
          return;
        }
        final brewNow = context.read<BrewController>();
        final recipeNow = context.read<RecipeWeighingController?>();
        final activeNow = brewNow.isArmed ||
            brewNow.isCountingDown ||
            brewNow.isPreInfusing ||
            brewNow.isExtracting ||
            (recipeNow?.isActive ?? false);
        final stillCurrent = ModalRoute.of(context)?.isCurrent ?? true;
        final update = context.read<UpdateController?>();
        if (!activeNow &&
            stillCurrent &&
            update != null &&
            update.shouldAutoPrompt &&
            update.availableUpdate?.versionLabel == promptVersion) {
          await showUpdateDialog(context, update);
        } else if (activeNow || !stillCurrent) {
          // Retry once active session or overlay finishes.
          _promptedVersion = null;
        }
        _updateDialogOpen = false;
      });
    }

    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final snackBottom = 64.0 + (bottomInset > 0 ? bottomInset + 6.0 : 18.0) + 12.0;

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: IndexedStack(
          index: _index,
          children: [
            TickerMode(
              enabled: _index == 0,
              child: BrewScreen(
                visible: _index == 0,
                onGoHistory: () => setState(() => _index = 2),
              ),
            ),
            if (hasRecipeScale)
              TickerMode(
                enabled: _index == 1,
                child: const RecipeScaleHomeScreen(),
              )
            else
              const SizedBox.shrink(),
            TickerMode(
              enabled: _index == 2,
              child: HistoryScreen(onGoBrew: () => setState(() => _index = 0)),
            ),
            TickerMode(
              enabled: _index == 3,
              child: const SettingsScreen(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: CremaNavBar(
        index: _index,
        locked: navLocked,
        onChanged: (i) {
          if (i == _index) return;
          if (brewActive) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(context.strings.navLockedWhileBrewing),
                  duration: const Duration(milliseconds: 1600),
                  margin: EdgeInsets.fromLTRB(20, 0, 20, snackBottom),
                ),
              );
            return;
          }
          if (recipeActive) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(context.strings.navLockedWhileWeighing),
                  duration: const Duration(milliseconds: 1600),
                  margin: EdgeInsets.fromLTRB(20, 0, 20, snackBottom),
                ),
              );
            return;
          }
          setState(() => _index = i);
        },
      ),
    );
  }
}
