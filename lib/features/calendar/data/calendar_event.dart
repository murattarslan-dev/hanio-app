/// Takvim olayi turleri (API `type`).
enum CalendarEventType {
  visit('visit', 'Ziyaret'),
  task('task', 'Görev'),
  receivable('receivable', 'Alacak'),
  payable('payable', 'Borç'),
  check('check', 'Çek'),
  note('promissory_note', 'Senet'),
  pos('pos', 'POS vadesi'),

  /// Tahmini duzenli odeme/tahsilat (API status: in | out). Kayit degil.
  forecast('forecast', 'Tahmin');

  const CalendarEventType(this.api, this.label);
  final String api;
  final String label;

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
  String get statusLabel => switch ((type, status)) {
        (CalendarEventType.visit, 'done') => 'Yapıldı',
        (CalendarEventType.visit, 'missed') => 'Yapılmadı',
        (CalendarEventType.task, 'done') => 'Tamamlandı',
        (CalendarEventType.task, 'in_progress') => 'Devam ediyor',
        (CalendarEventType.pos, 'withdrawable') => 'Çekilebilir',
        (CalendarEventType.forecast, _) => 'Tahmin',
        _ when overdue => 'Gecikti',
        (_, 'partial') => 'Kısmi ödendi',
        _ => '',
      };
}
