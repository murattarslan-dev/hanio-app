import 'package:flutter/material.dart';

/// Tercih ekraninda tur basliklari (API knownKinds ile ayni sira).
const notificationKindLabels = {
  'sign.signed': 'Teklif imzalandı',
  'sign.declined': 'Teklif reddedildi',
  'report.daily': 'Günlük rapor',
  'collection.reminder': 'Tahsilat hatırlatması',
  'tax.vat': 'KDV ödemesi',
};

const notificationKindHints = {
  'sign.signed': 'Müşteri teklifi uzaktan imzaladığında',
  'sign.declined': 'Müşteri teklifi reddettiğinde',
  'report.daily':
      'Hafta içi 10:00: kurlar, bugünkü ziyaretler, vadesi gelen ödemeler',
  'collection.reminder':
      'Her gün 14:00: bugünkü / geçmiş ödeme sözleri ve vadesi gelen çek/senetler (varsa)',
  'tax.vat':
      'Ay kapanınca hesaplanan KDV taslağı ve son güne 3 gün kala hatırlatma (şirket sahibi)',
};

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
    default:
      return Icons.notifications_outlined;
  }
}

/// Liste icin kisa zaman etiketi: "Az önce", "5 dk önce", "3 sa önce", "Dün",
/// ayni yil "12 Eki", eski yil "12.10.2025".
String notificationTimeLabel(DateTime at, DateTime now) {
  final diff = now.difference(at);
  if (diff.inMinutes < 1) return 'Az önce';
  if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  if (day == today) return '${diff.inHours} sa önce';
  if (today.difference(day).inDays == 1) return 'Dün';
  const months = [
    'Oca',
    'Şub',
    'Mar',
    'Nis',
    'May',
    'Haz',
    'Tem',
    'Ağu',
    'Eyl',
    'Eki',
    'Kas',
    'Ara'
  ];
  if (at.year == now.year) return '${at.day} ${months[at.month - 1]}';
  return '${at.day.toString().padLeft(2, '0')}.${at.month.toString().padLeft(2, '0')}.${at.year}';
}

/// Rozet metni: 0 -> null (rozet yok), 1-99 -> sayi, ustu "99+".
String? unreadBadgeText(int count) {
  if (count <= 0) return null;
  return count > 99 ? '99+' : '$count';
}
