import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';

/// Tercih ekraninda tur basliklari (API knownKinds ile ayni sira; etkin dil).
Map<String, String> get notificationKindLabels {
  final l = l10nCurrent;
  return {
    'sign.signed': l.notificationsKindSignSigned,
    'sign.declined': l.notificationsKindSignDeclined,
    'report.daily': l.notificationsKindReportDaily,
    'collection.reminder': l.notificationsKindCollectionReminder,
    'tax.vat': l.notificationsKindTaxVat,
    'credits.low': l.notificationsKindCreditsLow,
  };
}

Map<String, String> get notificationKindHints {
  final l = l10nCurrent;
  return {
    'sign.signed': l.notificationsKindHintSignSigned,
    'sign.declined': l.notificationsKindHintSignDeclined,
    'report.daily': l.notificationsKindHintReportDaily,
    'collection.reminder': l.notificationsKindHintCollectionReminder,
    'tax.vat': l.notificationsKindHintTaxVat,
    'credits.low': l.notificationsKindHintCreditsLow,
  };
}

String notificationKindLabel(String kind) =>
    notificationKindLabels[kind] ?? kind;

IconData notificationKindIcon(String kind) {
  switch (kind) {
    case 'sign.signed':
      return Icons.task_alt;
    case 'sign.declined':
      return Icons.cancel_outlined;
    case 'report.daily':
      return Icons.summarize_outlined;
    case 'collection.reminder':
      return Icons.event_note_outlined;
    case 'tax.vat':
      return Icons.account_balance_outlined;
    case 'credits.low':
      return Icons.confirmation_number_outlined;
    default:
      return Icons.notifications_outlined;
  }
}

/// Liste icin kisa zaman etiketi: "Az önce", "5 dk önce", "3 sa önce", "Dün",
/// ayni yil "12 Eki", eski yil "12.10.2025".
String notificationTimeLabel(DateTime at, DateTime now) {
  final l = l10nCurrent;
  final diff = now.difference(at);
  if (diff.inMinutes < 1) return l.notificationsTimeJustNow;
  if (diff.inMinutes < 60) return l.notificationsTimeMinutesAgo(diff.inMinutes);
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  if (day == today) return l.notificationsTimeHoursAgo(diff.inHours);
  if (today.difference(day).inDays == 1) return l.notificationsTimeYesterday;
  if (at.year == now.year) {
    return '${at.day} ${l.calendarMonthShort('${at.month}')}';
  }
  return '${at.day.toString().padLeft(2, '0')}.${at.month.toString().padLeft(2, '0')}.${at.year}';
}

/// Rozet metni: 0 -> null (rozet yok), 1-99 -> sayi, ustu "99+".
String? unreadBadgeText(int count) {
  if (count <= 0) return null;
  return count > 99 ? '99+' : '$count';
}
