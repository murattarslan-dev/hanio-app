import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Odeme (para cikisi) formunda gider / maas / vergi-SGK ve gelir-gider KPI
/// etiketleri (saf, testli). Hesap API'de yapilir (wallet/expense_logic.go);
/// buradaki fonksiyonlar yalniz formdaki onizleme ve gosterim icindir.

/// Formdaki kayit turu. Tahsilatta: partner (musteri) | income (carisiz gelir).
/// Odemede: partner (cari odemesi) | expense | payroll | tax.
const inKinds = ['partner', 'income'];
const outKinds = ['partner', 'expense', 'payroll', 'tax'];

Map<String, String> get kindLabels => {
      'partner': l10nCurrent.paymentsKindPartner,
      'income': l10nCurrent.paymentsKindIncome,
      'expense': l10nCurrent.paymentsKindExpense,
      'payroll': l10nCurrent.paymentsKindPayroll,
      'tax': l10nCurrent.paymentsKindTax,
    };

/// API'deki expense_kind'in liste/detaydaki adi.
Map<String, String> get expenseKindLabels => {
      'expense': l10nCurrent.paymentsKindExpense,
      'payroll': l10nCurrent.paymentsKindPayroll,
      'tax': l10nCurrent.paymentsExpenseKindTax,
    };

Map<String, String> get taxTypeLabels => {
      'income_tax': l10nCurrent.paymentsTaxTypeIncomeTax,
      'stamp_tax': l10nCurrent.paymentsTaxTypeStamp,
      'sgk': l10nCurrent.paymentsTaxTypeSgk,
      'vat': l10nCurrent.paymentsVat,
      'other': l10nCurrent.paymentsTaxTypeOther,
    };

/// Formdaki oneriler; kategori serbest metindir. Secilen oneri kayda
/// (API'ye) aynen yazilir; sirketin kategori listesi tek dilde kalsin diye
/// yerellestirilmez (bilincli istisna).
const defaultExpenseCategories = [
  'Kira',
  'Elektrik',
  'Su',
  'Doğalgaz',
  'İnternet / Telefon',
  'Yakıt',
  'Yemek',
  'Ofis malzemesi',
  'Kargo / Lojistik',
  'Muhasebe / Danışmanlık',
  'Bakım / Onarım',
  'Reklam / Pazarlama',
  'Banka masrafı',
  'Sigorta',
];

const defaultIncomeCategories = [
  'Faiz geliri',
  'Kira geliri',
  'Hurda / Atık satışı',
  'Teşvik / Hibe',
  'Diğer gelir',
];

const vatRateOptions = [0.0, 1.0, 10.0, 20.0];

double _r2(double v) => (v * 100).roundToDouble() / 100;

/// Genel gider: KDV (oran ile) ve kasadan cikacak toplam (KDV dahil - stopaj).
({double vat, double total}) expenseTotal(
    {required double base, required double vatRate, double withholding = 0}) {
  final vat = _r2(base * vatRate / 100);
  return (vat: vat, total: _r2(base + vat - withholding));
}

/// Tahmin/odenecek tutardan (KDV dahil - stopaj) gider formunun KDV haric
/// tabanini ve stopaj tutarini bulur: toplam = taban x (1 + kdv% - stopaj%).
({double base, double withholding}) expenseBaseFromTotal(double total,
    {double vatRate = 0, double withholdingRate = 0}) {
  final k = 1 + vatRate / 100 - withholdingRate / 100;
  if (total <= 0 || k <= 0) return (base: 0, withholding: 0);
  final base = _r2(total / k);
  return (base: base, withholding: _r2(base * withholdingRate / 100));
}

/// Maas: brutten isci kesintileri dusulunce net (kasadan cikan).
double payrollNet({
  required double gross,
  double sgkEmployee = 0,
  double unemploymentEmployee = 0,
  double incomeTax = 0,
  double stampTax = 0,
  double otherDeduction = 0,
}) =>
    _r2(gross -
        sgkEmployee -
        unemploymentEmployee -
        incomeTax -
        stampTax -
        otherDeduction);

/// Bordro kopyalama: onceki maas kaydinin kalemleri (alan -> tutar).
const payrollFields = [
  'gross_salary',
  'sgk_employee',
  'unemployment_employee',
  'income_tax',
  'stamp_tax',
  'other_deduction',
  'sgk_employer',
  'unemployment_employer',
];

Map<String, double> payrollCopy(Map<String, dynamic> pay) => {
      for (final k in payrollFields) k: _r2(_n(pay[k])),
    };

/// Isverenin toplam maliyeti: brut + isveren SGK + isveren issizlik.
double employerCost(
        {required double gross,
        double sgkEmployer = 0,
        double unemploymentEmployer = 0}) =>
    _r2(gross + sgkEmployer + unemploymentEmployer);

/// Ayin ilk gunu.
DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

/// Varsayilan donem: maas ayin 15'ine kadar gecen aya, sonra bu aya; vergi/SGK
/// her zaman gecen ayin beyani (muhtasar/SGK bir sonraki ay odenir).
DateTime defaultPeriod(String kind, DateTime today) {
  final prev = DateTime(today.year, today.month - 1);
  if (kind == 'tax') return prev;
  return today.day <= 15 ? prev : monthOf(today);
}

/// Donem secenekleri: gelecek ay + son 12 ay (yeniden eskiye).
List<DateTime> periodOptions(DateTime today) => [
      for (var i = -1; i < 12; i++) DateTime(today.year, today.month - i),
    ];

/// Ay adi (1-12): "Ekim".
String monthName(int month) {
  final l = l10nCurrent;
  return [
    l.paymentsMonthJanuary,
    l.paymentsMonthFebruary,
    l.paymentsMonthMarch,
    l.paymentsMonthApril,
    l.paymentsMonthMay,
    l.paymentsMonthJune,
    l.paymentsMonthJuly,
    l.paymentsMonthAugust,
    l.paymentsMonthSeptember,
    l.paymentsMonthOctober,
    l.paymentsMonthNovember,
    l.paymentsMonthDecember,
  ][month - 1];
}

/// Ay kisaltmasi (ilk 3 harf): "Kas".
String shortMonthName(int month) {
  final m = monthName(month);
  return m.length <= 3 ? m : m.substring(0, 3);
}

/// "Ekim 2026".
String periodLabel(DateTime d) => '${monthName(d.month)} ${d.year}';

/// API "2026-10" / "2026-10-01T00:00:00Z" -> "Ekim 2026" (bos ise '').
String periodText(dynamic v) {
  final s = (v ?? '').toString();
  if (s.length < 7) return '';
  final y = int.tryParse(s.substring(0, 4));
  final m = int.tryParse(s.substring(5, 7));
  if (y == null || m == null || m < 1 || m > 12) return '';
  return periodLabel(DateTime(y, m));
}

/// API'ye giden donem: "2026-10".
String periodParam(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

/// Liste/detayda kaydin "kime/nereden" adi: cari, maasta personel, vergide tur,
/// giderde kategori; hicbiri yoksa ''.
String paymentPartyLabel(Map<String, dynamic> p) {
  final cust = (p['customer_name'] ?? '').toString();
  if (cust.isNotEmpty) return cust;
  switch (p['expense_kind']) {
    case 'payroll':
      final n = (p['employee_name'] ?? '').toString();
      final per = periodText(p['period']);
      return [
        l10nCurrent.paymentsKindPayroll,
        if (n.isNotEmpty) n,
        if (per.isNotEmpty) per,
      ].join(' · ');
    case 'tax':
      final per = periodText(p['period']);
      return [
        taxTypeLabels[p['tax_type']] ?? l10nCurrent.paymentsKindTax,
        if (per.isNotEmpty) per,
      ].join(' · ');
  }
  return (p['category'] ?? '').toString();
}

double _n(dynamic v) => v is num ? v.toDouble() : (parseNum(v) ?? 0);

/// KPI kirilim satiri (summary.spending / summary.income).
class BreakdownLine {
  const BreakdownLine(this.label, this.amount, this.share, this.count,
      {this.key = ''});

  /// API grubu: `cat:<kategori>` | payroll | tax | `cust:<id>` | other.
  final String key;
  final String label;
  final double amount;

  /// Toplamdaki pay (%).
  final double share;
  final int count;

  static List<BreakdownLine> listOf(dynamic v) => [
        for (final e in (v as List?) ?? const [])
          if (e is Map)
            BreakdownLine(
              (e['label'] ?? '').toString(),
              _n(e['amount']),
              _n(e['share']),
              _n(e['count']).toInt(),
              key: (e['key'] ?? '').toString(),
            ),
      ];
}

/// KPI donemi (Bu ay, Gecen ay ...). to dahil gun.
class InsightRange {
  const InsightRange(this.key, this.label, this.from, this.to);
  final String key;
  final String label;
  final DateTime? from;
  final DateTime? to;
}

List<InsightRange> insightRanges(DateTime today) {
  final d = DateTime(today.year, today.month, today.day);
  final l = l10nCurrent;
  return [
    InsightRange(
        'month', l.paymentsRangeThisMonth, DateTime(d.year, d.month), d),
    InsightRange('last_month', l.paymentsRangeLastMonth,
        DateTime(d.year, d.month - 1), DateTime(d.year, d.month, 0)),
    InsightRange(
        'quarter', l.paymentsRangeQuarter, DateTime(d.year, d.month - 2), d),
    InsightRange('year', l.paymentsRangeThisYear, DateTime(d.year), d),
    InsightRange('all', l.paymentsRangeAll, null, null),
  ];
}

/// Varsayilan KPI donemi: ayin ilk 5 gunu "Bu ay" neredeyse bostur, gecen ay.
String defaultInsightRange(DateTime today) =>
    today.day <= 5 ? 'last_month' : 'month';

/// Donem aciklamasi: "Bu ay (1–3 Kasım 2026)", "Tümü (tüm kayıtlar)".
String rangeCaption(InsightRange r, DateTime today) {
  final f = r.from, t = r.to;
  if (f == null || t == null) {
    return l10nCurrent.paymentsRangeCaptionAll(r.label);
  }
  final m = monthName(t.month);
  final span = f.year == t.year && f.month == t.month
      ? '${f.day}–${t.day} $m ${t.year}'
      : '${f.day} ${monthName(f.month)}${f.year == t.year ? '' : ' ${f.year}'} – ${t.day} $m ${t.year}';
  return l10nCurrent.paymentsRangeCaption(r.label, span);
}

/// Tahmini vergi kartinda gosterilecek veri var mi (gelir ya da gider)?
bool estimateHasData(Map<String, dynamic> d) {
  final t = (d['totals'] as Map?) ?? const {};
  return _n(t['income']).abs() > 0.005 || _n(t['cost']).abs() > 0.005;
}

/// KDV kartinda hesap var mi (herhangi bir donemde KDV ya da odeme)?
bool vatHasData(Map<String, dynamic> v) {
  for (final e in (v['periods'] as List?) ?? const []) {
    if (e is! Map) continue;
    for (final k in const ['output', 'input', 'payable', 'paid', 'carry_in']) {
      if (_n(e[k]).abs() > 0.005) return true;
    }
  }
  return false;
}

enum VatTone { open, due, overdue, paid, none }

/// KDV donem satirinin durumu. Kapanmis ayda kalan varsa (taslak olsun ya da
/// henuz acilmamis olsun) "ödenecek"; son gun gectiyse "gecikti".
({String label, VatTone tone, double amount, double remaining}) vatPeriodStatus(
    Map<String, dynamic> v, DateTime today) {
  final payable = _n(v['payable']);
  final remaining = _r2(payable - _n(v['paid']));
  final due = DateTime.tryParse('${v['due_date'] ?? ''}');
  final day = DateTime(today.year, today.month, today.day);
  final late =
      due != null && day.isAfter(DateTime(due.year, due.month, due.day));
  final l = l10nCurrent;
  if (v['closed'] != true) {
    return (
      label: l.paymentsVatStatusOpen,
      tone: VatTone.open,
      amount: payable,
      remaining: remaining
    );
  }
  if (remaining > 0.005) {
    final when = due == null ? '' : l.paymentsVatStatusLastDay(dayText(due));
    final draft = v['draft_id'] != null;
    return (
      label: late
          ? l.paymentsVatStatusLate(when)
          : draft
              ? l.paymentsVatStatusAwaiting(when)
              : l.paymentsVatStatusDue(when),
      tone: late ? VatTone.overdue : VatTone.due,
      amount: remaining,
      remaining: remaining
    );
  }
  if (payable > 0.005) {
    return (
      label: l.paymentsVatStatusPaid,
      tone: VatTone.paid,
      amount: payable,
      remaining: 0
    );
  }
  final carry = _n(v['carry_out']);
  if (carry > 0.005) {
    return (
      label: l.paymentsVatStatusCarry(money(carry, currency: 'TRY')),
      tone: VatTone.none,
      amount: 0,
      remaining: 0
    );
  }
  return (
    label: l.paymentsVatStatusNone,
    tone: VatTone.none,
    amount: 0,
    remaining: 0
  );
}

/// Duzenli odeme tahmini (GET /payments/forecast) satiri. TAHMINDIR: hicbir
/// toplama/bakiyeye katilmaz, ekranda "Tahmin" etiketiyle gosterilir.
class ForecastEntry {
  const ForecastEntry({
    required this.date,
    required this.label,
    required this.direction,
    required this.kind,
    required this.amount,
    this.confidence = 'medium',
    this.category,
    this.taxType,
    this.customerId,
    this.key = '',
    this.employeeId,
    this.vatRate,
    this.withholdingRate,
  });

  final DateTime date;
  final String label;
  final String direction; // in | out
  final String kind; // payroll | tax | expense | income | partner
  final double amount;
  final String confidence; // high | medium
  final String? category;
  final String? taxType;
  final String? customerId;

  /// Kalip anahtari (gizleme: POST /payments/forecast/dismiss).
  final String key;
  final String? employeeId;

  /// Giderde son kaydin KDV / stopaj orani (%); form tabani bunlarla hesaplar.
  final double? vatRate;
  final double? withholdingRate;

  bool get incoming => direction == 'in';

  static ForecastEntry? fromJson(Map<String, dynamic> j) {
    final d = DateTime.tryParse('${j['date']}');
    if (d == null) return null;
    return ForecastEntry(
      date: DateTime(d.year, d.month, d.day),
      label: (j['label'] ?? '').toString(),
      direction: (j['direction'] ?? 'out').toString(),
      kind: (j['kind'] ?? '').toString(),
      amount: _n(j['amount']),
      confidence: (j['confidence'] ?? 'medium').toString(),
      category: j['category'] as String?,
      taxType: j['tax_type'] as String?,
      customerId: j['customer_id'] as String?,
      key: (j['key'] ?? '').toString(),
      employeeId: j['employee_id'] as String?,
      vatRate: (j['vat_rate'] as num?)?.toDouble(),
      withholdingRate: (j['withholding_rate'] as num?)?.toDouble(),
    );
  }

  static List<ForecastEntry> listOf(dynamic v) => [
        for (final e in (v as List?) ?? const [])
          if (e is Map)
            if (ForecastEntry.fromJson(Map<String, dynamic>.from(e))
                case final f?)
              f,
      ];

  Map<String, dynamic> toJson() => {
        'date':
            '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'label': label,
        'direction': direction,
        'kind': kind,
        'amount': amount,
        'confidence': confidence,
        if (category != null) 'category': category,
        if (taxType != null) 'tax_type': taxType,
        if (customerId != null) 'customer_id': customerId,
        if (key.isNotEmpty) 'key': key,
        if (employeeId != null) 'employee_id': employeeId,
        if (vatRate != null) 'vat_rate': vatRate,
        if (withholdingRate != null) 'withholding_rate': withholdingRate,
      };

  /// Formun on doldurma turu: kategori -> gider/gelir, cari -> partner.
  String get formKind => switch (kind) {
        'payroll' || 'tax' || 'expense' || 'income' => kind,
        _ => 'partner',
      };

  /// "12 Kas" (ay kisaltmasi).
  String get shortDate => '${date.day} ${shortMonthName(date.month)}';
}
