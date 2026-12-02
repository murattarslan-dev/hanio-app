import '../../../l10n/l10n.dart';

/// Takvim olayi turleri (API `type`).
enum CalendarEventType {
  visit('visit'),
  task('task'),
  receivable('receivable'),
  payable('payable'),
  check('check'),
  note('promissory_note'),
  pos('pos'),

  /// Tahmini duzenli odeme/tahsilat (API status: in | out). Kayit degil.
  forecast('forecast');

  const CalendarEventType(this.api);
  final String api;

  // Kullaniciya gorunen ad: presentation/calendar_l10n.dart eventTypeLabel.

  static CalendarEventType? parse(String? s) {
    for (final t in values) {
      if (t.api == s) return t;
    }
    return null;
  }

  /// Para hareketi mi (gun ozetinde toplanir). Tahmin toplama girmez.
  bool get isMoney => this != visit && this != task && this != forecast;

  /// Giris (alacak, cek/senet tahsili, POS) mi; borc cikistir.
  bool get isIncoming => isMoney && this != payable;
}

String _two(int n) => n.toString().padLeft(2, '0');

/// DateTime -> "YYYY-MM-DD" (yerel gun).
String ymd(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Gun basi (saat/dakika atilir).
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class CalendarEvent {
  const CalendarEvent({
    required this.date,
    required this.type,
    required this.title,
    this.time,
    this.endTime,
    this.endDate,
    this.subtitle = '',
    this.amount,
    this.currency = 'TRY',
    this.amountTry,
    this.status = '',
    this.overdue = false,
    this.refType = '',
    this.refId,
    this.forecast,
  });

  final DateTime date;
  final CalendarEventType type;
  final String title;
  final String? time;

  /// Bitis saati (HH:MM); [endDate] yalniz bitis baska gundeyse (YYYY-MM-DD).
  final String? endTime;
  final String? endDate;
  final String subtitle;
  final double? amount;
  final String currency;
  final double? amountTry;
  final String status;
  final bool overdue;
  final String refType;
  final String? refId;

  /// type = forecast: tahmin satiri (dokununca kaydet / gizle sayfasi).
  final Map<String, dynamic>? forecast;

  /// Bilinmeyen tur null doner (yeni API turu eski istemciyi bozmasin).
  static CalendarEvent? fromJson(Map<String, dynamic> j) {
    final type = CalendarEventType.parse(j['type'] as String?);
    final date = DateTime.tryParse('${j['date']}');
    if (type == null || date == null) return null;
    return CalendarEvent(
      date: dayOnly(date),
      type: type,
      title: (j['title'] ?? '').toString(),
      time: j['time'] as String?,
      endTime: j['end_time'] as String?,
      endDate: j['end_date'] as String?,
      subtitle: (j['subtitle'] ?? '').toString(),
      amount: (j['amount'] as num?)?.toDouble(),
      currency: (j['currency'] ?? 'TRY').toString(),
      amountTry: (j['amount_try'] as num?)?.toDouble(),
      status: (j['status'] ?? '').toString(),
      overdue: j['overdue'] == true,
      refType: (j['ref_type'] ?? '').toString(),
      refId: j['ref_id'] as String?,
      forecast: j['forecast'] is Map
          ? Map<String, dynamic>.from(j['forecast'] as Map)
          : null,
    );
  }

  /// Kullaniciya gosterilen durum; bossa gosterilmez.
  String get statusLabel {
    final l = l10nCurrent;
    return switch ((type, status)) {
      (CalendarEventType.visit, 'done') => l.calendarStatusVisitDone,
      (CalendarEventType.visit, 'missed') => l.calendarStatusVisitMissed,
      (CalendarEventType.task, 'done') => l.calendarStatusTaskDone,
      (CalendarEventType.task, 'in_progress') => l.calendarStatusTaskInProgress,
      (CalendarEventType.pos, 'withdrawable') =>
        l.calendarStatusPosWithdrawable,
      (CalendarEventType.forecast, _) => l.calendarStatusForecast,
      _ when overdue => l.calendarStatusOverdue,
      (_, 'partial') => l.calendarStatusPartial,
      _ => '',
    };
  }
}
