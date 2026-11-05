import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// Kisayol: `context.l10n.commonRetry`. Metinler lib/l10n/parts/*.arb.
///
/// Yerellestirme delegesi agacta yoksa (yalin MaterialApp kullanan eski
/// testler, delegesiz onizleme) Turkce metinlere duser; hata vermez.
extension L10nX on BuildContext {
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ?? _fallback;
}

final AppLocalizations _fallback = lookupAppLocalizations(const Locale('tr'));

AppLocalizations _current = _fallback;

/// Context'siz kod (form dogrulayicilari, `apiErrorMessage`, bicim
/// yardimcilari) icin etkin metinler. `MaterialApp.builder` her build'de
/// [setL10nCurrent] ile gunceller; o zamana kadar (ve testlerde) Turkce.
AppLocalizations get l10nCurrent => _current;

/// Etkin dili gunceller; null gelirse Turkceye doner.
void setL10nCurrent(AppLocalizations? l) => _current = l ?? _fallback;
