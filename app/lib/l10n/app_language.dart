import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The languages Crema ships with. English is always the default so the app
/// opens in the same language for new installs.
enum AppLanguage {
  en('en', 'English'),
  th('th', 'ไทย');

  const AppLanguage(this.code, this.nativeName);

  final String code;
  final String nativeName;

  static AppLanguage fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return AppLanguage.en;
  }
}

/// Stores the selected language and notifies the widget tree when it changes.
class LocaleController extends ChangeNotifier {
  LocaleController(this._prefs)
      : _language = AppLanguage.fromCode(_prefs.getString(storageKey));

  static const storageKey = 'crema.language';

  final SharedPreferences _prefs;
  AppLanguage _language;

  AppLanguage get language => _language;
  bool get isThai => _language == AppLanguage.th;

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) return;
    _language = language;
    notifyListeners();
    await _prefs.setString(storageKey, language.code);
  }
}

/// Provides the current language to every widget below it.
///
/// Widgets that ask for [AppStrings] through the context subscribe to this
/// scope, so switching the language rebuilds only the text that uses it.
class LocaleScope extends InheritedNotifier<LocaleController> {
  const LocaleScope({
    super.key,
    required LocaleController controller,
    required super.child,
  }) : super(notifier: controller);

  static LocaleController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<LocaleScope>()
        ?.notifier;
  }

  static LocaleController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, 'No LocaleScope found above this context.');
    return controller!;
  }
}
