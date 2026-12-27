import 'package:crema/app.dart';
import 'package:crema/l10n/app_language.dart';
import 'package:crema/l10n/app_strings.dart';
import 'package:crema/models/shot.dart';
import 'package:crema/screens/settings_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/utils/format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWatch implements Stopwatch {
  Duration _elapsed = Duration.zero;
  bool _running = false;

  @override
  int get frequency => 1000000;

  @override
  int get elapsedTicks => _elapsed.inMicroseconds;

  @override
  Duration get elapsed => _elapsed;

  @override
  int get elapsedMicroseconds => _elapsed.inMicroseconds;

  @override
  int get elapsedMilliseconds => _elapsed.inMilliseconds;

  @override
  bool get isRunning => _running;

  @override
  void start() => _running = true;

  @override
  void stop() => _running = false;

  @override
  void reset() {
    _elapsed = Duration.zero;
    _running = false;
  }

  void advance(Duration duration) {
    if (_running) _elapsed += duration;
  }
}

typedef _Deps = ({
  ScaleController scale,
  ShotRepository repo,
  BrewController brew,
  LocaleController locale,
  SharedPreferences prefs,
  _FakeWatch scaleWatch,
  _FakeWatch brewWatch,
  _FakeWatch phaseWatch,
});

Future<_Deps> _setUp({String? savedLanguage}) async {
  final initialValues = <String, Object>{};
  if (savedLanguage != null) {
    initialValues[LocaleController.storageKey] = savedLanguage;
  }
  SharedPreferences.setMockInitialValues(initialValues);
  final prefs = await SharedPreferences.getInstance();
  final scaleWatch = _FakeWatch();
  final brewWatch = _FakeWatch();
  final phaseWatch = _FakeWatch();
  final scale = ScaleController(demoWatch: scaleWatch);
  final repo = ShotRepository(prefs);
  await repo.load();
  final brew = BrewController(
    scale: scale,
    repository: repo,
    prefs: prefs,
    watch: brewWatch,
    phaseWatch: phaseWatch,
  );
  final locale = LocaleController(prefs);
  return (
    scale: scale,
    repo: repo,
    brew: brew,
    locale: locale,
    prefs: prefs,
    scaleWatch: scaleWatch,
    brewWatch: brewWatch,
    phaseWatch: phaseWatch,
  );
}

Widget _app(_Deps deps) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ScaleController>.value(value: deps.scale),
      ChangeNotifierProvider<ShotRepository>.value(value: deps.repo),
      ChangeNotifierProvider<BrewController>.value(value: deps.brew),
    ],
    child: LocaleScope(
      controller: deps.locale,
      child: const CremaApp(),
    ),
  );
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  test('English is the default and Thai copy is complete', () {
    expect(AppLanguage.fromCode(null), AppLanguage.en);
    expect(AppLanguage.fromCode('en'), AppLanguage.en);
    expect(AppLanguage.fromCode('fr'), AppLanguage.en);
    expect(AppLanguage.fromCode('th'), AppLanguage.th);

    final en = AppStrings(AppLanguage.en);
    final th = AppStrings(AppLanguage.th);

    expect(en.settingsTitle, 'Settings');
    expect(th.settingsTitle, 'ตั้งค่า');
    expect(th.diagnosisLabel(ShotDiagnosis.fast), 'เร็วเกินไป');
    expect(th.tasteName('Sweet'), 'หวาน');
    expect(th.cremaName(1), 'โกลเดน');
    expect(th.flowCurveAppears, 'เส้นฟลว์จะแสดงที่นี่');
    expect(th.noShotsTitle, 'ยังไม่มีช็อต');
    expect(th.firstDripSettingTitle, 'เกณฑ์หยดแรก');
  });

  test('Thai dates use Thai day and month names', () {
    final now = DateTime.now();
    expect(
      formatShotDate(now, language: AppLanguage.th),
      startsWith('วันนี้ ·'),
    );
    expect(
      formatShotDate(
        now.subtract(const Duration(days: 1)),
        language: AppLanguage.th,
      ),
      startsWith('เมื่อวาน ·'),
    );

    final old = DateTime(2020, 1, 15, 9, 30);
    expect(formatShortDate(old, language: AppLanguage.th), '15 ม.ค.');
    expect(formatShotDate(old, language: AppLanguage.th), 'พ. 15 ม.ค. · 09:30');
  });

  test('LocaleController persists the selected language', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = LocaleController(prefs);
    addTearDown(controller.dispose);

    expect(controller.language, AppLanguage.en);
    var notifications = 0;
    controller.addListener(() => notifications++);

    await controller.setLanguage(AppLanguage.th);
    expect(controller.language, AppLanguage.th);
    expect(controller.isThai, isTrue);
    expect(prefs.getString(LocaleController.storageKey), 'th');

    await controller.setLanguage(AppLanguage.th);
    expect(notifications, 1);
  });

  testWidgets('Settings switches the whole app to Thai and remembers it',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    await tester.pumpWidget(_app(deps));
    await tester.pumpAndSettle();

    expect(find.text('Brew'), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
    await tester.pumpAndSettle();

    final settingsList = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('ไทย'),
      300,
      scrollable: settingsList,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ไทย'));
    await tester.pumpAndSettle();

    expect(deps.locale.language, AppLanguage.th);
    expect(deps.prefs.getString(LocaleController.storageKey), 'th');
    expect(find.text('ตั้งค่า'), findsWidgets);
    expect(find.text('ปรับแต่งการทำงานของคุณ'), findsOneWidget);
    expect(find.text('เครื่องชั่ง'), findsWidgets);

    await tester.tap(find.byIcon(LucideIcons.coffee).last);
    await tester.pumpAndSettle();
    expect(find.text('ชง'), findsOneWidget);
    expect(find.text('ช็อตสด'), findsWidgets);
  });

  testWidgets('Thai layout fits a compact phone while extracting',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp(savedLanguage: 'th');
    deps.scale.enableDemo();
    await tester.pumpWidget(_app(deps));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byIcon(Icons.play_arrow_rounded));
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(deps.brew.isArmed, isTrue);
    deps.phaseWatch.advance(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 60));
    expect(deps.brew.isCountingDown, isTrue);
    deps.phaseWatch.advance(Duration(seconds: deps.brew.countdownSeconds));
    await tester.pump(const Duration(milliseconds: 60));
    expect(deps.brew.isPreInfusing, isTrue);
    expect(tester.takeException(), isNull);

    // Run the demo clock until the Thai extraction dashboard is live.
    for (var i = 0; i < 40 && !deps.brew.isExtracting; i++) {
      deps.scaleWatch.advance(const Duration(milliseconds: 100));
      deps.brewWatch.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(deps.brew.isExtracting, isTrue);
    expect(find.text('เอสเพรสโซ'), findsWidgets);
    expect(find.text('กำลังชง'), findsOneWidget);
    expect(tester.takeException(), isNull);

    deps.brew.cancel();
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('a saved Thai choice is restored on launch', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp(savedLanguage: 'th');
    await tester.pumpWidget(_app(deps));
    await tester.pumpAndSettle();

    expect(deps.locale.language, AppLanguage.th);
    expect(find.text('ชง'), findsOneWidget);
    expect(find.text('ช็อตสด'), findsWidgets);
    expect(find.text('เชื่อมต่อ'), findsOneWidget);
  });
}
