import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// Kisayol: `context.l10n.commonRetry`. Metinler lib/l10n/parts/*.arb.
extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
