import '../../../l10n/l10n.dart';

/// Ziyaret tipi (API `type`) -> yerel etiket; bilinmeyen tipte null.
String? visitTypeLabel(AppLocalizations l, String type) => switch (type) {
      'planned' => l.visitsTypePlanned,
      'unplanned' => l.visitsTypeUnplanned,
      _ => null,
    };
