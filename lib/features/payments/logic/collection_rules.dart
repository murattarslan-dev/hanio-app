import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Tahsilat takibi etiketleri ve metinleri (saf). Gecikme / dilim API'den
/// gelir (GET /collections); app yeniden hesaplamaz.

/// Ust filtre cipleri: (etiket, bucket).
List<(String, String)> get collectionBuckets => [
      (l10nCurrent.paymentsCollOverdue, 'overdue'),
      (l10nCurrent.paymentsCollToday, 'today'),
      (l10nCurrent.paymentsCollWeek, 'week'),
      (l10nCurrent.paymentsCollPromises, 'promise'),
      (l10nCurrent.paymentsFilterAll, ''),
    ];

/// Gecikme dilimi cipleri (vadesi gecen icinde).
List<(String, String)> get agingBuckets => [
      (l10nCurrent.paymentsAging0to30, '0_30'),
      (l10nCurrent.paymentsAging31to60, '31_60'),
      (l10nCurrent.paymentsAging60plus, '60_plus'),
    ];

Map<String, String> get agingLabels => {
      'current': l10nCurrent.paymentsAgingCurrent,
      '0_30': l10nCurrent.paymentsAging0to30,
      '31_60': l10nCurrent.paymentsAging31to60,
      '60_plus': l10nCurrent.paymentsAging60plus,
    };

Map<String, String> get promiseStateLabels => {
      'upcoming': l10nCurrent.paymentsPromiseStateUpcoming,
      'due_today': l10nCurrent.paymentsPromiseStateDueToday,
      'late': l10nCurrent.paymentsPromiseStateLate,
      'kept': l10nCurrent.paymentsPromiseKept,
      'broken': l10nCurrent.paymentsPromiseBroken,
      'cancelled': l10nCurrent.paymentsPromiseStateCancelled,
      'open': l10nCurrent.paymentsNoteKindNote,
    };

/// Gecikme metni: "12 gün gecikmiş" / "Vadesi gelmedi".
String overdueText(int days) => days > 0
    ? l10nCurrent.paymentsOverdueDays(days)
    : l10nCurrent.paymentsAgingCurrent;

/// "Söz: 06.11.2026 · 5.000,00 TRY" (tarih ISO ya da YYYY-MM-DD).
String promiseText(Map<String, dynamic> p) {
  final tr = dayText(p['date'] ?? p['promise_date']);
  final amt = p['amount'] ?? p['promise_amount'];
  return l10nCurrent.paymentsPromiseLine(
      tr, money(amt, currency: (p['currency'] ?? 'TRY').toString()));
}

/// Soz formu dogrulamasi (API ile ayni kural): tarih bugun ya da sonrasi,
/// tutar > 0. Hata metni ya da null.
String? validatePromise(DateTime? date, double? amount, DateTime today) {
  if (date == null) return l10nCurrent.paymentsPromiseDateRequired;
  final t = DateTime(today.year, today.month, today.day);
  if (DateTime(date.year, date.month, date.day).isBefore(t)) {
    return l10nCurrent.paymentsPromiseDatePast;
  }
  if (amount == null || amount <= 0) {
    return l10nCurrent.paymentsFormAmountRequired;
  }
  return null;
}

/// Soz/not kapatildiginda SnackBar metni ("Geri al" ile birlikte gosterilir).
String noteClosedMessage(String kind, String status) {
  final promise = kind == 'promise';
  return switch (status) {
    'kept' => l10nCurrent.paymentsPromiseMarkedKept,
    'broken' => l10nCurrent.paymentsPromiseMarkedBroken,
    _ => promise
        ? l10nCurrent.paymentsPromiseWithdrawn
        : l10nCurrent.paymentsNoteWithdrawn,
  };
}
