import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/recipe_models.dart';

/// Shot lifecycle events spoken by [VoiceAssistant].
enum VoiceEvent {
  start,
  preInfusion,
  firstDrip,
  stop,
  saved,
}

/// Abstract TTS engine so [VoiceAssistant] can be unit-tested without native
/// platform channels.
abstract class TtsEngine {
  Future<void> setLanguage(String language);
  Future<void> setSpeechRate(double rate);
  Future<void> setVolume(double volume);
  Future<void> setPitch(double pitch);
  Future<void> awaitSpeakCompletion(bool awaitCompletion);
  Future<List<Map<String, String>>> getVoices();
  Future<void> setVoice(Map<String, String> voice);
  Future<void> speak(String text);
  Future<void> stop();
}

/// Production [TtsEngine] backed by `flutter_tts` using the device's built-in
/// TTS service (no cloud APIs or keys required).
class FlutterTtsEngine implements TtsEngine {
  FlutterTtsEngine() : _tts = FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> setLanguage(String language) async {
    await _tts.setLanguage(language);
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    await _tts.setSpeechRate(rate);
  }

  @override
  Future<void> setVolume(double volume) async {
    await _tts.setVolume(volume);
  }

  @override
  Future<void> setPitch(double pitch) async {
    await _tts.setPitch(pitch);
  }

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) async {
    await _tts.awaitSpeakCompletion(awaitCompletion);
  }

  @override
  Future<List<Map<String, String>>> getVoices() async {
    final raw = await _tts.getVoices;
    if (raw is! List) return const [];
    final voices = <Map<String, String>>[];
    for (final item in raw) {
      if (item is Map) {
        final mapped = <String, String>{};
        item.forEach((key, value) {
          if (key != null && value != null) {
            mapped[key.toString()] = value.toString();
          }
        });
        if (mapped.isNotEmpty) voices.add(mapped);
      }
    }
    return voices;
  }

  @override
  Future<void> setVoice(Map<String, String> voice) async {
    await _tts.setVoice(voice);
  }

  @override
  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}

/// Persisted settings and speech coordinator for CREMA V23 Voice Assistant.
///
/// Speaks once per shot event using the device TTS engine. Failures are caught
/// gracefully so brewing, timing, Bluetooth scale reading, and shot saving are
/// never interrupted.
class VoiceAssistant extends ChangeNotifier {
  VoiceAssistant({
    required this.prefs,
    TtsEngine? engine,
  }) : _engine = engine ?? FlutterTtsEngine() {
    _loadPrefs();
  }

  final SharedPreferences prefs;
  final TtsEngine _engine;

  static const _kEnabled = 'crema.voice.enabled';
  static const _kLanguage = 'crema.voice.language';
  static const _kRate = 'crema.voice.rate';
  static const _kVolume = 'crema.voice.volume';
  static const _kEventStart = 'crema.voice.event.start';
  static const _kEventPreInfusion = 'crema.voice.event.preInfusion';
  static const _kEventFirstDrip = 'crema.voice.event.firstDrip';
  static const _kEventStop = 'crema.voice.event.stop';
  static const _kEventSaved = 'crema.voice.event.saved';
  static const _kRecipeAlertsEnabled = 'crema.voice.recipeAlerts';

  static const double minRate = 0.2;
  static const double maxRate = 1.0;
  static const double defaultRate = 0.48;
  static const double defaultVolume = 1.0;

  static const Map<VoiceEvent, String> thaiPhrases = {
    VoiceEvent.start: 'เตรียมเริ่มการสกัดค่ะ',
    VoiceEvent.preInfusion: 'เริ่ม Pre-infusion ค่ะ',
    VoiceEvent.firstDrip: 'ตรวจพบกาแฟแล้วค่ะ เริ่ม Extraction',
    VoiceEvent.stop: 'สิ้นสุดการสกัดค่ะ',
    VoiceEvent.saved: 'บันทึกข้อมูลเรียบร้อยค่ะ',
  };

  static const Map<VoiceEvent, String> englishPhrases = {
    VoiceEvent.start: 'Preparing extraction.',
    VoiceEvent.preInfusion: 'Starting pre-infusion.',
    VoiceEvent.firstDrip: 'First drip detected. Starting extraction.',
    VoiceEvent.stop: 'Extraction complete.',
    VoiceEvent.saved: 'Shot saved successfully.',
  };

  static const String thaiTestPhrase =
      'ทดสอบเสียงผู้ช่วย Crema ค่ะ พร้อมเริ่มการสกัดแล้วค่ะ';
  static const String englishTestPhrase =
      'Crema voice assistant is ready for extraction.';

  // Recipe Scale Mode critical tolerance-alert phrases (exact required copy).
  static const String thaiRecipeBelowPhrase =
      'น้ำหนักต่ำกว่าช่วงที่กำหนดแล้วค่ะ';
  static const String thaiRecipeAbovePhrase =
      'น้ำหนักเกินช่วงที่กำหนดแล้วค่ะ';
  static const String englishRecipeBelowPhrase =
      'Ingredient weight is below the allowed range.';
  static const String englishRecipeAbovePhrase =
      'Ingredient weight is above the allowed range.';

  bool _enabled = true;
  AppLanguage _language = AppLanguage.th;
  double _rate = defaultRate;
  double _volume = defaultVolume;
  final Map<VoiceEvent, bool> _eventEnabled = {
    VoiceEvent.start: true,
    VoiceEvent.preInfusion: true,
    VoiceEvent.firstDrip: true,
    VoiceEvent.stop: true,
    VoiceEvent.saved: true,
  };

  bool _recipeAlertsEnabled = true;
  ToleranceStatus? _lastRecipeAlertStatus;

  final Set<VoiceEvent> _spokenThisShot = <VoiceEvent>{};
  bool _engineConfigured = false;
  bool _available = true;
  String? _selectedVoiceName;
  String? _lastError;
  Future<void> _speechQueue = Future<void>.value();
  bool _disposed = false;

  bool get enabled => _enabled;
  bool get recipeAlertsEnabled => _recipeAlertsEnabled;
  AppLanguage get language => _language;
  double get rate => _rate;
  double get volume => _volume;
  bool get available => _available;
  String? get selectedVoiceName => _selectedVoiceName;
  String? get lastError => _lastError;

  bool isEventEnabled(VoiceEvent event) => _eventEnabled[event] ?? true;

  /// Exact spoken phrase for [event] in the selected [language].
  String phraseFor(VoiceEvent event, {AppLanguage? overrideLanguage}) {
    final lang = overrideLanguage ?? _language;
    return lang == AppLanguage.th
        ? thaiPhrases[event]!
        : englishPhrases[event]!;
  }

  String testPhrase({AppLanguage? overrideLanguage}) {
    final lang = overrideLanguage ?? _language;
    return lang == AppLanguage.th ? thaiTestPhrase : englishTestPhrase;
  }

  /// Exact spoken alert phrase for out-of-range Recipe Scale weights, or
  /// `null` for acceptable statuses ([ToleranceStatus.withinRange] and
  /// [ToleranceStatus.exactTarget], including boundary equality).
  String? recipeAlertPhraseFor(
    ToleranceStatus status, {
    AppLanguage? overrideLanguage,
  }) {
    final lang = overrideLanguage ?? _language;
    switch (status) {
      case ToleranceStatus.belowRange:
        return lang == AppLanguage.th
            ? thaiRecipeBelowPhrase
            : englishRecipeBelowPhrase;
      case ToleranceStatus.aboveRange:
        return lang == AppLanguage.th
            ? thaiRecipeAbovePhrase
            : englishRecipeAbovePhrase;
      case ToleranceStatus.withinRange:
      case ToleranceStatus.exactTarget:
        return null;
    }
  }

  void _loadPrefs() {
    _enabled = prefs.getBool(_kEnabled) ?? true;
    final storedLang = prefs.getString(_kLanguage);
    _language = storedLang == null
        ? AppLanguage.th
        : AppLanguage.fromCode(storedLang);
    _rate = (prefs.getDouble(_kRate) ?? defaultRate)
        .clamp(minRate, maxRate)
        .toDouble();
    _volume = (prefs.getDouble(_kVolume) ?? defaultVolume)
        .clamp(0.0, 1.0)
        .toDouble();
    _eventEnabled[VoiceEvent.start] = prefs.getBool(_kEventStart) ?? true;
    _eventEnabled[VoiceEvent.preInfusion] =
        prefs.getBool(_kEventPreInfusion) ?? true;
    _eventEnabled[VoiceEvent.firstDrip] =
        prefs.getBool(_kEventFirstDrip) ?? true;
    _eventEnabled[VoiceEvent.stop] = prefs.getBool(_kEventStop) ?? true;
    _eventEnabled[VoiceEvent.saved] = prefs.getBool(_kEventSaved) ?? true;
    _recipeAlertsEnabled = prefs.getBool(_kRecipeAlertsEnabled) ?? true;
  }

  static String _keyFor(VoiceEvent event) {
    switch (event) {
      case VoiceEvent.start:
        return _kEventStart;
      case VoiceEvent.preInfusion:
        return _kEventPreInfusion;
      case VoiceEvent.firstDrip:
        return _kEventFirstDrip;
      case VoiceEvent.stop:
        return _kEventStop;
      case VoiceEvent.saved:
        return _kEventSaved;
    }
  }

  void setEnabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    prefs.setBool(_kEnabled, value);
    if (!value) unawaited(_safeStop());
    notifyListeners();
  }

  void setLanguage(AppLanguage value) {
    if (_language == value) return;
    _language = value;
    _engineConfigured = false;
    _selectedVoiceName = null;
    prefs.setString(_kLanguage, value.code);
    notifyListeners();
  }

  void setRate(double value) {
    final next = value.clamp(minRate, maxRate).toDouble();
    if ((next - _rate).abs() < 1e-6) return;
    _rate = next;
    _engineConfigured = false;
    prefs.setDouble(_kRate, next);
    notifyListeners();
  }

  void setVolume(double value) {
    final next = value.clamp(0.0, 1.0).toDouble();
    if ((next - _volume).abs() < 1e-6) return;
    _volume = next;
    _engineConfigured = false;
    prefs.setDouble(_kVolume, next);
    notifyListeners();
  }

  void setEventEnabled(VoiceEvent event, bool value) {
    if (_eventEnabled[event] == value) return;
    _eventEnabled[event] = value;
    prefs.setBool(_keyFor(event), value);
    notifyListeners();
  }

  void setRecipeAlertsEnabled(bool value) {
    if (_recipeAlertsEnabled == value) return;
    _recipeAlertsEnabled = value;
    prefs.setBool(_kRecipeAlertsEnabled, value);
    notifyListeners();
  }

  /// Clears recipe-step alert deduplication so the next ingredient (or a
  /// reweigh) can announce out-of-range status fresh.
  void resetRecipeStep() {
    _lastRecipeAlertStatus = null;
  }

  /// Announces an out-of-range Recipe Scale weight with strict deduplication.
  ///
  /// - Speaks ONLY for [ToleranceStatus.belowRange] and
  ///   [ToleranceStatus.aboveRange].
  /// - NEVER speaks for [ToleranceStatus.withinRange] or
  ///   [ToleranceStatus.exactTarget] (including Min/Max boundary equality).
  /// - Does not repeat the same status continuously, but WILL speak when the
  ///   status transitions from below to above (or back).
  /// - Never alters shot-analyzer deduplication state.
  bool announceRecipeAlert(ToleranceStatus status) {
    if (_disposed) return false;
    if (!_enabled || !_recipeAlertsEnabled) return false;

    final phrase = recipeAlertPhraseFor(status);
    if (phrase == null) {
      // Returning to an acceptable range clears the previous alert state so a
      // subsequent drift out of range is properly announced again.
      _lastRecipeAlertStatus = null;
      return false;
    }
    if (_lastRecipeAlertStatus == status) return false;
    _lastRecipeAlertStatus = status;
    unawaited(_enqueueSpeak(phrase, interrupt: true));
    return true;
  }

  /// Clears per-shot deduplication flags so the next shot announces every
  /// enabled event again once.
  void resetShot() {
    _spokenThisShot.clear();
  }

  /// Speaks [event] once per shot when Voice Assistant and the event toggle
  /// are enabled.
  void onShotEvent(VoiceEvent event) {
    if (_disposed) return;
    if (!_enabled || !isEventEnabled(event)) return;
    if (_spokenThisShot.contains(event)) return;
    _spokenThisShot.add(event);

    final text = phraseFor(event);
    final queued = event == VoiceEvent.saved;
    unawaited(_enqueueSpeak(text, interrupt: !queued));
  }

  /// Speaks a test sample immediately using the current voice settings.
  /// Returns `true` if the TTS engine accepted the request.
  Future<bool> speakTest() async {
    if (_disposed) return false;
    return _enqueueSpeak(testPhrase(), interrupt: true);
  }

  Future<bool> _enqueueSpeak(String text, {required bool interrupt}) {
    if (interrupt) {
      final current = Future<bool>(() async {
        await _safeStop();
        return _speakNow(text);
      });
      _speechQueue = current.then((_) {});
      return current;
    }
    final next = _speechQueue.then((_) => _speakNow(text));
    _speechQueue = next.then((_) {});
    return next;
  }

  Future<bool> _speakNow(String text) async {
    if (_disposed) return false;
    try {
      await _configureEngineIfNeeded();
      await _engine.speak(text);
      _available = true;
      _lastError = null;
      return true;
    } catch (e) {
      _available = false;
      _lastError = e.toString();
      if (!_disposed) notifyListeners();
      return false;
    }
  }

  Future<void> _safeStop() async {
    try {
      await _engine.stop();
    } catch (_) {
      // Ignore stop failures when engine isn't initialized.
    }
  }

  Future<void> _configureEngineIfNeeded() async {
    if (_engineConfigured) return;
    final targetLocale = _language == AppLanguage.th ? 'th-TH' : 'en-US';
    await _engine.awaitSpeakCompletion(true);
    await _engine.setLanguage(targetLocale);
    await _engine.setSpeechRate(_rate);
    await _engine.setVolume(_volume);
    await _engine.setPitch(1.0);

    try {
      final voices = await _engine.getVoices();
      final preferred = pickPreferredVoice(voices, _language);
      if (preferred != null) {
        await _engine.setVoice(preferred);
        _selectedVoiceName = preferred['name'];
      } else {
        _selectedVoiceName = null;
      }
    } catch (_) {
      // Some TTS engines do not support listing/selecting individual voices.
      _selectedVoiceName = null;
    }

    _engineConfigured = true;
    if (!_disposed) notifyListeners();
  }

  /// Selects the best available voice for [language], preferring a female
  /// voice when metadata or voice names indicate one.
  @visibleForTesting
  static Map<String, String>? pickPreferredVoice(
    List<Map<String, String>> voices,
    AppLanguage language,
  ) {
    if (voices.isEmpty) return null;
    final prefix = language == AppLanguage.th ? 'th' : 'en';
    final matching = voices.where((voice) {
      final locale = (voice['locale'] ?? '').toLowerCase();
      return locale == prefix || locale.startsWith('$prefix-') || locale.startsWith('${prefix}_');
    }).toList();
    if (matching.isEmpty) return null;

    int score(Map<String, String> voice) {
      var s = 0;
      final name = (voice['name'] ?? '').toLowerCase();
      final locale = (voice['locale'] ?? '').toLowerCase();
      final gender = (voice['gender'] ?? '').toLowerCase();

      if (language == AppLanguage.th && locale.contains('th-th')) s += 4;
      if (language == AppLanguage.en && locale.contains('en-us')) s += 4;

      if (gender == 'female') s += 30;
      if (gender == 'male') s -= 30;

      const femaleHints = <String>[
        'female',
        'woman',
        'kanya',
        'premwadee',
        'samantha',
        'karen',
        'moira',
        'tessa',
        'zira',
        'susan',
        'aria',
        'jenny',
        'ava',
        'emma',
        'salli',
        'joanna',
        'th-th-x-thb',
        'th-th-x-thc',
        'wavenet-c',
        'neural2-c',
      ];
      const maleHints = <String>[
        'male',
        'man',
        'niwat',
        'pattara',
        'daniel',
        'david',
        'alex',
        'mark',
        'thomas',
        'arthur',
        'fred',
        'th-th-x-thd',
      ];

      if (femaleHints.any(name.contains)) s += 20;
      if (maleHints.any(name.contains)) s -= 20;
      if (name.contains('local')) s += 2;
      return s;
    }

    matching.sort((a, b) => score(b).compareTo(score(a)));
    return matching.first;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_safeStop());
    super.dispose();
  }
}
