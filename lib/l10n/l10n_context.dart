import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

extension LocalizationContext on BuildContext {
  /// The strings in the current language. Widgets that use this are rebuilt
  /// when the language changes.
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
