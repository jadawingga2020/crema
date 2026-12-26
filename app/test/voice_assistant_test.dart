import 'dart:async';

import 'package:crema/l10n/app_language.dart';
import 'package:crema/models/scale_reading.dart';
import 'package:crema/screens/settings_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/services/voice_assistant.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTtsEngine implements TtsEngine {
  final List<String> spoken = [];
  final List<String> languages = [];
  final List<double> rates = [];
  final List<double> volumes = [];
  Map<String, String>? selectedVoice;
  List<Map<String, String>> voices = const [];
  bool shouldThrow = false;
  int stopCalls = 0;

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) async {}

  @override
  Future<List<Map<String, String>>> getVoices() async => voices;

  @override
  Future<void> setLanguage(String language) async {
    if (shouldThrow) throw StateError('TTS unavailable');
    languages.add(language);
  }

  @override
  Future<void> setPitch(double pitch) async {}

  @override
  Future<void> setSpeechRate(double rate) async => rates.add(rate);

  @override
  Future<void> setVoice(Map<String, String> voice) async {
    selectedVoice = voice;
  }

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);

  @override
  Future<void> speak(String text) async {
    if (shouldThrow) throw StateError('TTS unavailable');
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }
}

Future<void> _pumpMicrotasks() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeScaleController extends ScaleController {
  _FakeScaleController({required super.prefs});

  final StreamController<ScaleReading> _ctrl =
      StreamController<ScaleReading>.broadcast();
  bool _connected = true;
  double _grams = 0;

  @override
  ScaleStatus get status =>
      _connected ? ScaleStatus.connected : ScaleStatus.disconnected;

  @override
  bool get isConnected => _connected;

  @override
  bool get isDemo => false;

  @override
  double get grams => _grams;

  @override
  bool get stable => true;

  @override
  Stream<ScaleReading> get readings => _ctrl.stream;

  void emit(double grams, DateTime at) {
    _grams = grams;
    _ctrl.add(
      ScaleReading(grams: grams, stable: true, timestamp: at),
    );
  }

  @override
  void dispose() {
    _connected = false;
    _ctrl.close();
    super.dispose();
  }
}

class _ManualStopwatch implements Stopwatch {
  int _micros = 0;
  bool _running = false;

  void advanceMs(int ms) => _micros += ms * 1000;

  @override
  int get elapsedMicroseconds => _micros;

  @override
  int get elapsedMilliseconds => _micros ~/ 1000;

  @override
  Duration get elapsed => Duration(microseconds: _micros);

  @override
  int get elapsedTicks => _micros;

  @override
  int get frequency => 1000000;

  @override
  bool get isRunning => _running;

  @override
  void reset() => _micros = 0;

  @override
  void start() => _running = true;

  @override
  void stop() => _running = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('VoiceAssistant', () {
    test('uses exact required Thai phrases and deduplicates per shot', () async {
      final prefs = await SharedPreferences.getInstance();
      final engine = _FakeTtsEngine();
      final voice = VoiceAssistant(prefs: prefs, engine: engine);
      addTearDown(voice.dispose);

      voice.onShotEvent(VoiceEvent.start);
      voice.onShotEvent(VoiceEvent.start);
      voice.onShotEvent(VoiceEvent.preInfusion);
      voice.onShotEvent(VoiceEvent.firstDrip);
      voice.onShotEvent(VoiceEvent.firstDrip);
      voice.onShotEvent(VoiceEvent.stop);
      voice.onShotEvent(VoiceEvent.saved);
      await _pumpMicrotasks();

      expect(engine.spoken, [
        'เตรียมเริ่มการสกัดค่ะ',
        'เริ่ม Pre-infusion ค่ะ',
        'ตรวจพบกาแฟแล้วค่ะ เริ่ม Extraction',
        'สิ้นสุดการสกัดค่ะ',
        'บันทึกข้อมูลเรียบร้อยค่ะ',
      ]);
      expect(engine.languages.last, 'th-TH');

      // Resetting for a new shot allows speaking Start again once.
      voice.resetShot();
      voice.onShotEvent(VoiceEvent.start);
      await _pumpMicrotasks();
      expect(engine.spoken.last, 'เตรียมเริ่มการสกัดค่ะ');
      expect(engine.spoken.length, 6);
    });

    test('prefers female voices when listing device voices', () {
      final voices = <Map<String, String>>[
        {'name': 'th-th-x-thd-local', 'locale': 'th-TH', 'gender': 'male'},
        {'name': 'Kanya', 'locale': 'th-TH', 'gender': 'female'},
        {'name': 'Samantha', 'locale': 'en-US', 'gender': 'female'},
        {'name': 'Daniel', 'locale': 'en-US', 'gender': 'male'},
      ];

      expect(
        VoiceAssistant.pickPreferredVoice(voices, AppLanguage.th)?['name'],
        'Kanya',
      );
      expect(
        VoiceAssistant.pickPreferredVoice(voices, AppLanguage.en)?['name'],
        'Samantha',
      );
    });

    test('persists enabled, language, rate, volume, and per-event toggles',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final engine = _FakeTtsEngine();
      final voice = VoiceAssistant(prefs: prefs, engine: engine);

      voice.setEnabled(false);
      voice.setLanguage(AppLanguage.en);
      voice.setRate(0.75);
      voice.setVolume(0.6);
      voice.setEventEnabled(VoiceEvent.preInfusion, false);
      voice.dispose();

      final reloaded = VoiceAssistant(prefs: prefs, engine: _FakeTtsEngine());
      addTearDown(reloaded.dispose);
      expect(reloaded.enabled, isFalse);
      expect(reloaded.language, AppLanguage.en);
      expect(reloaded.rate, closeTo(0.75, 0.001));
      expect(reloaded.volume, closeTo(0.6, 0.001));
      expect(reloaded.isEventEnabled(VoiceEvent.preInfusion), isFalse);
      expect(reloaded.isEventEnabled(VoiceEvent.start), isTrue);
    });

    test('speaks English phrases and handles unavailable TTS gracefully',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final engine = _FakeTtsEngine();
      final voice = VoiceAssistant(prefs: prefs, engine: engine);
      addTearDown(voice.dispose);

      voice.setLanguage(AppLanguage.en);
      final ok = await voice.speakTest();
      expect(ok, isTrue);
      expect(engine.languages.last, 'en-US');
      expect(engine.spoken.last, VoiceAssistant.englishTestPhrase);

      engine.shouldThrow = true;
      final failed = await voice.speakTest();
      expect(failed, isFalse);
      expect(voice.available, isFalse);
    });

    test('BrewController triggers start, stop, and saved voice cues once',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final engine = _FakeTtsEngine();
      final voice = VoiceAssistant(prefs: prefs, engine: engine);
      final scale = _FakeScaleController(prefs: prefs);
      final repo = ShotRepository(prefs);
      await repo.load();
      final watch = _ManualStopwatch();
      final brew = BrewController(
        scale: scale,
        repository: repo,
        prefs: prefs,
        watch: watch,
        voice: voice,
      );
      addTearDown(() {
        brew.dispose();
        scale.dispose();
        voice.dispose();
      });

      final t0 = DateTime(2026, 12, 26, 8, 0);
      brew.arm();
      await _pumpMicrotasks();
      expect(engine.spoken, contains('เตรียมเริ่มการสกัดค่ะ'));
      brew.cancel();

      await brew.start(baseline: 0);
      scale.emit(10, t0);
      await _pumpMicrotasks();
      watch.advanceMs(5000);
      scale.emit(36, t0.add(const Duration(seconds: 5)));
      await _pumpMicrotasks();
      await brew.stop();
      await _pumpMicrotasks();

      expect(engine.spoken, contains('สิ้นสุดการสกัดค่ะ'));
      expect(engine.spoken, contains('บันทึกข้อมูลเรียบร้อยค่ะ'));
    });

    testWidgets('SettingsScreen exposes Voice Assistant controls and test button',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final prefs = await SharedPreferences.getInstance();
      final engine = _FakeTtsEngine()
        ..voices = [
          {'name': 'Kanya', 'locale': 'th-TH', 'gender': 'female'},
        ];
      final voice = VoiceAssistant(prefs: prefs, engine: engine);
      final scale = ScaleController(prefs: prefs)..init();
      final repo = ShotRepository(prefs);
      await repo.load();
      final brew = BrewController(
        scale: scale,
        repository: repo,
        prefs: prefs,
        voice: voice,
      );
      final locale = LocaleController(prefs);
      addTearDown(() {
        brew.dispose();
        scale.dispose();
        voice.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ScaleController>.value(value: scale),
            ChangeNotifierProvider<ShotRepository>.value(value: repo),
            ChangeNotifierProvider<BrewController>.value(value: brew),
            ChangeNotifierProvider<VoiceAssistant>.value(value: voice),
          ],
          child: LocaleScope(
            controller: locale,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('settings-voice-card')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-voice-enabled-switch')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-voice-rate-slider')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-voice-volume-slider')),
        findsOneWidget,
      );

      final testButton = find.byKey(const ValueKey('settings-voice-test-button'));
      await tester.ensureVisible(testButton);
      await tester.pumpAndSettle();
      await tester.tap(testButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(engine.spoken, contains(VoiceAssistant.thaiTestPhrase));
      expect(engine.selectedVoice?['name'], 'Kanya');
      expect(tester.takeException(), isNull);
    });
  });
}
