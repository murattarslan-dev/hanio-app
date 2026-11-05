import '../../../core/utils/format.dart';

/// Tahsilat takibi etiketleri ve metinleri (saf). Gecikme / dilim API'den
/// gelir (GET /collections); app yeniden hesaplamaz.

/// Ust filtre cipleri: (etiket, bucket).
const collectionBuckets = [
  ('Vadesi geçen', 'overdue'),
  ('Bugün', 'today'),
  ('7 gün', 'week'),
  ('Sözler', 'promise'),
  ('Tümü', ''),
];

/// Gecikme dilimi cipleri (vadesi gecen icinde).
const agingBuckets = [
  ('0-30 gün', '0_30'),
  ('31-60 gün', '31_60'),
  ('60+ gün', '60_plus'),
];

const agingLabels = {
  'current': 'Vadesi gelmedi',
  '0_30': '0-30 gün',
  '31_60': '31-60 gün',
  '60_plus': '60+ gün',
};

const promiseStateLabels = {
  'upcoming': 'Söz verildi',
  'due_today': 'Söz bugün',
  'late': 'Söz geçti',
  'kept': 'Tutuldu',
  'broken': 'Tutulmadı',
  'cancelled': 'Geri çekildi',
  'open': 'Not',
};

/// Gecikme metni: "12 gün gecikmiş" / "Vadesi gelmedi".
String overdueText(int days) =>
    days > 0 ? '$days gün gecikmiş' : 'Vadesi gelmedi';

/// "Söz: 06.11.2026 · 5.000,00 TRY" (tarih ISO ya da YYYY-MM-DD).
String promiseText(Map<String, dynamic> p) {
  final d = (p['date'] ?? p['promise_date'] ?? '').toString().split('T').first;
  final parts = d.split('-');
  final tr = parts.length == 3 ? '${parts[2]}.${parts[1]}.${parts[0]}' : d;
  final amt = p['amount'] ?? p['promise_amount'];
  return 'Söz: $tr · ${money(amt, currency: (p['currency'] ?? 'TRY').toString())}';
}

/// Soz formu dogrulamasi (API ile ayni kural): tarih bugun ya da sonrasi,
/// tutar > 0. Hata metni ya da null.
String? validatePromise(DateTime? date, double? amount, DateTime today) {
  if (date == null) return 'Söz tarihi seç';
  final t = DateTime(today.year, today.month, today.day);
  if (DateTime(date.year, date.month, date.day).isBefore(t)) {
    return 'Söz tarihi geçmişte olamaz';
  }
  if (amount == null || amount <= 0) return 'Tutar gir';
  return null;
}

/// Soz/not kapatildiginda SnackBar metni ("Geri al" ile birlikte gosterilir).
String noteClosedMessage(String kind, String status) {
  final promise = kind == 'promise';
  return switch (status) {
    'kept' => 'Söz tutuldu olarak işaretlendi',
    'broken' => 'Söz tutulmadı olarak işaretlendi',
    _ => promise ? 'Söz geri çekildi' : 'Not geri çekildi',
  };
}
