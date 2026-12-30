import 'package:crema/l10n/app_language.dart';
import 'package:crema/screens/recipe_sheet.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:crema/utils/format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_fakes.dart';

Future<
  ({
    BrewController brew,
    ScaleController scale,
    ShotRepository repo,
    LocaleController locale,
  })
>
_createDeps({
  double dose = 18.0,
  double ratio = 2.0,
  AppLanguage language = AppLanguage.en,
}) async {
  SharedPreferences.setMockInitialValues({
    'crema.dose': dose,
    'crema.ratio': ratio,
    LocaleController.storageKey: language.code,
  });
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
  final locale = LocaleController(prefs);
  return (brew: brew, scale: scale, repo: repo, locale: locale);
}

Widget _wrapSheet(BrewController brew, LocaleController locale) {
  return LocaleScope(
    controller: locale,
    child: ChangeNotifierProvider<BrewController>.value(
      value: brew,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showRecipeSheet(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('formatBrewRatio', () {
    test('formats clean 1-decimal and non-zero 2-decimal ratios', () {
      expect(formatRatioNumber(2.0), '2.0');
      expect(formatRatioNumber(1.5), '1.5');
      expect(formatRatioNumber(37 / 20.5), '1.8');
      expect(formatRatioNumber(38 / 20.5), '1.85');
      expect(formatBrewRatio(1.8536), '1:1.85');
      expect(formatBrewRatio(double.nan), '1:0.0');
    });
  });

  group('RecipeSheet free inputs', () {
    testWidgets('supports custom dose 20.5g and target yield 37g', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = await _createDeps();
      await tester.pumpWidget(_wrapSheet(deps.brew, deps.locale));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('recipe-dose-input')),
        '20.5',
      );
      await tester.pump();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('recipe-target-input')),
            )
            .controller!
            .text,
        '41.0',
      );

      await tester.tap(find.byKey(const ValueKey('recipe-target-input')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('recipe-target-input')),
        '37',
      );
      await tester.pump();

      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('recipe-ratio-input')))
            .controller!
            .text,
        '1.8',
      );

      await tester.tap(find.byKey(const ValueKey('recipe-save-btn')));
      await tester.pumpAndSettle();

      expect(deps.brew.dose, closeTo(20.5, 0.001));
      expect(deps.brew.target, closeTo(37.0, 0.001));
      expect(deps.brew.ratio, closeTo(37.0 / 20.5, 0.0001));
    });

    testWidgets('supports custom ratio 1.85 and updates target yield', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = await _createDeps(dose: 20.5, ratio: 2.0);
      await tester.pumpWidget(_wrapSheet(deps.brew, deps.locale));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('recipe-ratio-input')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('recipe-ratio-input')),
        '1.85',
      );
      await tester.pump();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('recipe-target-input')),
            )
            .controller!
            .text,
        '37.93',
      );

      await tester.tap(find.byKey(const ValueKey('recipe-save-btn')));
      await tester.pumpAndSettle();

      expect(deps.brew.dose, closeTo(20.5, 0.001));
      expect(deps.brew.ratio, closeTo(1.85, 0.0001));
      expect(deps.brew.target, closeTo(37.925, 0.001));
    });

    testWidgets('preset chips and validation work correctly', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = await _createDeps();
      await tester.pumpWidget(_wrapSheet(deps.brew, deps.locale));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('recipe-ratio-preset-2.5')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('recipe-ratio-input')))
            .controller!
            .text,
        '2.5',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('recipe-target-input')),
            )
            .controller!
            .text,
        '45.0',
      );

      // Out-of-range dose blocks save and shows inline error.
      await tester.enterText(
        find.byKey(const ValueKey('recipe-dose-input')),
        '50',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('recipe-save-btn')));
      await tester.pump();

      expect(find.text('Dose must be 8–40 g'), findsOneWidget);
      expect(deps.brew.dose, 18.0);
    });

    testWidgets('renders Thai copy without overflow on 320px width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = await _createDeps(
        dose: 20.5,
        ratio: 38.0 / 20.5,
        language: AppLanguage.th,
      );
      await tester.pumpWidget(_wrapSheet(deps.brew, deps.locale));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('อัปเดตสูตร'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('recipe-ratio-input')))
            .controller!
            .text,
        '1.85',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('rejects duplicate decimal separator without truncating digits',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = await _createDeps(dose: 18.5, ratio: 2.0);
      await tester.pumpWidget(_wrapSheet(deps.brew, deps.locale));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final doseField = find.byKey(const ValueKey('recipe-dose-input'));
      final controller = tester.widget<TextField>(doseField).controller!;
      expect(controller.text, '18.5');
      await tester.enterText(doseField, '18..5');
      await tester.pump();
      // Rejecting invalid text preserves the prior valid value instead of
      // truncating to "18.".
      expect(controller.text, '18.5');
    });
  });
}
