import 'package:crema/models/shot.dart';
import 'package:crema/screens/profile_sheet.dart';
import 'package:crema/screens/result_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ResultScreen toggles body quality rating back to 0',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = ShotRepository(prefs);
    await repo.load();
    final shot = Shot(
      id: 'rate-1',
      date: DateTime(2026, 12, 30, 9, 0),
      dose: 18,
      yieldGrams: 36,
      duration: 28,
      ratio: 2.0,
      avgFlow: 36 / 28,
      peakFlow: 2.1,
      firstDrop: 4.0,
      preinfusion: 4.0,
      diagnosis: ShotDiagnosis.balanced,
      target: 36,
      cremaScore: 3,
    );
    await repo.add(shot);

    await tester.pumpWidget(
      ChangeNotifierProvider<ShotRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: ResultScreen(shot: shot),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 / 5'), findsOneWidget);
    final thirdBar = find.bySemanticsLabel('Body / quality 3/5');
    await tester.ensureVisible(thirdBar);
    await tester.pumpAndSettle();
    await tester.tap(thirdBar);
    await tester.pumpAndSettle();

    expect(find.text('Not rated'), findsOneWidget);
    expect(repo.shots.firstWhere((s) => s.id == 'rate-1').cremaScore, 0);
  });

  testWidgets('ProfileSheet renders enlarged step buttons cleanly on 320px',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final scale = ScaleController(demoWatch: FakeWatch());
    final repo = ShotRepository(prefs);
    await repo.load();
    final brew = BrewController(
      scale: scale,
      repository: repo,
      prefs: prefs,
      watch: FakeWatch(),
      phaseWatch: FakeWatch(),
    );
    addTearDown(() {
      brew.dispose();
      scale.dispose();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<BrewController>.value(
        value: brew,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showProfileSheet(context),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byKey(const ValueKey('profile-pre-min-plus'))).width,
      greaterThanOrEqualTo(30),
    );
    expect(tester.takeException(), isNull);
  });
}
