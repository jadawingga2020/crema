import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/brew_screen.dart';
import '../screens/history_screen.dart';
import '../screens/settings_screen.dart';
import '../state/update_controller.dart';
import '../widgets/app_background.dart';
import '../widgets/crema_nav_bar.dart';
import '../widgets/update_dialog.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;
  String? _promptedVersion;

  @override
  Widget build(BuildContext context) {
    final promptVersion = context.select<UpdateController?, String?>((update) {
      if (update == null || !update.shouldAutoPrompt) return null;
      return update.availableUpdate?.versionLabel;
    });
    if (promptVersion != null && _promptedVersion != promptVersion) {
      _promptedVersion = promptVersion;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final update = context.read<UpdateController?>();
        if (update != null &&
            update.shouldAutoPrompt &&
            update.availableUpdate?.versionLabel == promptVersion) {
          showUpdateDialog(context, update);
        }
      });
    }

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
                onGoHistory: () => setState(() => _index = 1),
              ),
            ),
            TickerMode(
              enabled: _index == 1,
              child: HistoryScreen(onGoBrew: () => setState(() => _index = 0)),
            ),
            TickerMode(
              enabled: _index == 2,
              child: const SettingsScreen(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: CremaNavBar(
        index: _index,
        onChanged: (i) => setState(() => _index = i),
      ),
    );
  }
}
