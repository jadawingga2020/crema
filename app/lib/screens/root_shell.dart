import 'package:flutter/material.dart';

import '../screens/brew_screen.dart';
import '../screens/history_screen.dart';
import '../screens/settings_screen.dart';
import '../widgets/app_background.dart';
import '../widgets/crema_nav_bar.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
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
