import 'package:flutter/widgets.dart';

import 'app_language.dart';
import 'app_strings.dart';

extension AppLocalizationX on BuildContext {
  /// The selected language, or English when no [LocaleScope] is present
  /// (widget tests, previews and isolated screens).
  AppLanguage get appLanguage =>
      LocaleScope.maybeOf(this)?.language ?? AppLanguage.en;

  /// Shorthand for the current copy. Calling this also subscribes the widget
  /// to language changes.
  AppStrings get strings => AppStrings(appLanguage);
}
