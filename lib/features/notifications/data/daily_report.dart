/// Gunluk rapor icerigi (bildirim kaydinin `data` alani; API
/// notification.DailyReport). Eksik alanlar bos/0 kabul edilir.
class DailyReport {
  const DailyReport({
    required this.day,
    this.rates = const [],
    this.visitsTotal = 0,
    this.visitsDone = 0,
    this.visits = const [],
    this.dueCount = 0,
    this.overdueCount = 0,
    this.dueAmount = 0,
    this.payments = const [],
    this.checksDueCount = 0,
    this.checksDueAmount = 0,
    this.checks = const [],
    this.promises = const [],
    this.expiringCount = 0,
    this.expiredCount = 0,
    this.expiring = const [],
  });

  final DateTime? day;
  final List<ReportRate> rates;
  final int visitsTotal;
  final int visitsDone;
  final List<ReportVisit> visits;
  final int dueCount;
  final int overdueCount;
  final double dueAmount; // TRY karsiligi
  final List<ReportPayment> payments;

  /// Bugun ya da once vadesi gelen, portfoyde/tahsilde cek-senetler.
  final int checksDueCount;
  final double checksDueAmount; // TRY karsiligi
  final List<ReportCheck> checks;

  /// Bugun ya da once tarihli acik odeme sozleri.
  final List<ReportPromise> promises;

  /// SKT'si 30 gun icinde dolacak / dolmus stoktaki parti-seri satirlari.
  final int expiringCount;
  final int expiredCount;
  final List<ReportExpiring> expiring;

  /// Listede gosterilenden fazlasi var mi (API ilk 5'i gonderir).
  bool get moreVisits => visitsTotal > visits.length;
  bool get morePayments => dueCount > payments.length;
  bool get moreChecks => checksDueCount > checks.length;
  bool get moreExpiring => expiringCount > expiring.length;

  factory DailyReport.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(Object? v) => [
          for (final e in (v as List?) ?? const [])
            Map<String, dynamic>.from(e as Map)
        ];
    return DailyReport(
      day: DateTime.tryParse('${j['day'] ?? ''}'),
      rates: list(j['rates']).map(ReportRate.fromJson).toList(),
      visitsTotal: _int(j['visits_total']),
      visitsDone: _int(j['visits_done']),
      visits: list(j['visits']).map(ReportVisit.fromJson).toList(),
      dueCount: _int(j['due_count']),
      overdueCount: _int(j['overdue_count']),
      dueAmount: _num(j['due_amount']),
      payments: list(j['payments']).map(ReportPayment.fromJson).toList(),
      checksDueCount: _int(j['checks_due_count']),
      checksDueAmount: _num(j['checks_due_amount']),
      checks: list(j['checks']).map(ReportCheck.fromJson).toList(),
      promises: list(j['promises']).map(ReportPromise.fromJson).toList(),
      expiringCount: _int(j['expiring_count']),
      expiredCount: _int(j['expired_count']),
      expiring: list(j['expiring']).map(ReportExpiring.fromJson).toList(),
    );
  }
}

class ReportRate {
  const ReportRate({required this.currency, required this.rate, this.date});
  final String currency;
  final double rate;
  final DateTime? date;

  factory ReportRate.fromJson(Map<String, dynamic> j) => ReportRate(
        currency: '${j['currency'] ?? ''}',
        rate: _num(j['rate']),
        date: DateTime.tryParse('${j['date'] ?? ''}'),
      );
}

class ReportVisit {
  const ReportVisit(
      {required this.id,
      this.time = '',
      this.endTime = '',
      this.customer = '',
      this.user = '',
      this.done = false});
  final String id;
  final String time; // HH:MM
  final String endTime; // planlanan bitis HH:MM (yoksa bos)
  final String customer;
  final String user;
  final bool done;

  factory ReportVisit.fromJson(Map<String, dynamic> j) => ReportVisit(
        id: '${j['id'] ?? ''}',
        time: '${j['time'] ?? ''}',
        endTime: '${j['end_time'] ?? ''}',
        customer: '${j['customer'] ?? ''}',
        user: '${j['user'] ?? ''}',
        done: j['done'] == true,
      );
}

class ReportPayment {
  const ReportPayment(
      {required this.orderId,
      this.code = '',
      this.customer = '',
      this.dueDate,
      this.amount = 0,
      this.overdue = false});
  final String orderId;
  final String code;
  final String customer;
  final DateTime? dueDate;
  final double amount; // TRY karsiligi kalan
  final bool overdue;

  factory ReportPayment.fromJson(Map<String, dynamic> j) => ReportPayment(
        orderId: '${j['order_id'] ?? ''}',
        code: '${j['code'] ?? ''}',
        customer: '${j['customer'] ?? ''}',
        dueDate: DateTime.tryParse('${j['due_date'] ?? ''}'),
        amount: _num(j['amount']),
        overdue: j['overdue'] == true,
      );
}

class ReportCheck {
  const ReportCheck(
      {required this.id,
      this.kind = 'check',
      this.no = '',
      this.customer = '',
      this.dueDate,
      this.amount = 0,
      this.status = ''});
  final String id;
  final String kind; // check | promissory_note
  final String no;
  final String customer;
  final DateTime? dueDate;
  final double amount; // TRY karsiligi
  final String status; // in_portfolio | deposited

  factory ReportCheck.fromJson(Map<String, dynamic> j) => ReportCheck(
        id: '${j['id'] ?? ''}',
        kind: '${j['kind'] ?? 'check'}',
        no: '${j['no'] ?? ''}',
        customer: '${j['customer'] ?? ''}',
        dueDate: DateTime.tryParse('${j['due_date'] ?? ''}'),
        amount: _num(j['amount']),
        status: '${j['status'] ?? ''}',
      );
}

class ReportPromise {
  const ReportPromise(
      {required this.customerId,
      this.customer = '',
      this.date,
      this.amount = 0,
      this.user = '',
      this.late = false});
  final String customerId;
  final String customer;
  final DateTime? date;
  final double amount;
  final String user;

  /// Soz tarihi gecmis (tutulmamis).
  final bool late;

  factory ReportPromise.fromJson(Map<String, dynamic> j) => ReportPromise(
        customerId: '${j['customer_id'] ?? ''}',
        customer: '${j['customer'] ?? ''}',
        date: DateTime.tryParse('${j['date'] ?? ''}'),
        amount: _num(j['amount']),
        user: '${j['user'] ?? ''}',
        late: j['late'] == true,
      );
}

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

class ReportExpiring {
  const ReportExpiring(
      {this.product = '',
      this.warehouse = '',
      this.lotNo = '',
      this.serialNo = '',
      this.expiry,
      this.quantity = 0,
      this.unit = '',
      this.daysLeft = 0});
  final String product;
  final String warehouse;
  final String lotNo;
  final String serialNo;
  final DateTime? expiry;
  final double quantity;
  final String unit;
  final int daysLeft; // gecmisse eksi

  factory ReportExpiring.fromJson(Map<String, dynamic> j) => ReportExpiring(
        product: '${j['product'] ?? ''}',
        warehouse: '${j['warehouse'] ?? ''}',
        lotNo: '${j['lot_no'] ?? ''}',
        serialNo: '${j['serial_no'] ?? ''}',
        expiry: DateTime.tryParse('${j['expiry_date'] ?? ''}'),
        quantity: _num(j['quantity']),
        unit: '${j['unit'] ?? ''}',
        daysLeft: _int(j['days_left']),
      );
}
