import '../../../core/utils/format.dart';

/// Odeme (para cikisi) formunda gider / maas / vergi-SGK ve gelir-gider KPI
/// etiketleri (saf, testli). Hesap API'de yapilir (wallet/expense_logic.go);
/// buradaki fonksiyonlar yalniz formdaki onizleme ve gosterim icindir.

/// Formdaki kayit turu. Tahsilatta: partner (musteri) | income (carisiz gelir).
/// Odemede: partner (cari odemesi) | expense | payroll | tax.
const inKinds = ['partner', 'income'];
const outKinds = ['partner', 'expense', 'payroll', 'tax'];

const kindLabels = {
  'partner': 'Cari',
  'income': 'Diğer gelir',
  'expense': 'Gider',
  'payroll': 'Maaş',
  'tax': 'Vergi / SGK',
};

/// API'deki expense_kind'in liste/detaydaki adi.
const expenseKindLabels = {
  'expense': 'Gider',
  'payroll': 'Maaş',
  'tax': 'Vergi / SGK ödemesi',
};

const taxTypeLabels = {
  'income_tax': 'Gelir vergisi (muhtasar)',
  'stamp_tax': 'Damga vergisi',
  'sgk': 'SGK primi',
  'vat': 'KDV',
  'other': 'Diğer vergi / harç',
};

/// Formdaki oneriler; kategori serbest metindir.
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

const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

/// "Ekim 2026".
String periodLabel(DateTime d) => '${_months[d.month - 1]} ${d.year}';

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
        'Maaş',
        if (n.isNotEmpty) n,
        if (per.isNotEmpty) per,
      ].join(' · ');
    case 'tax':
      final per = periodText(p['period']);
      return [
        taxTypeLabels[p['tax_type']] ?? 'Vergi / SGK',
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
  return [
    InsightRange('month', 'Bu ay', DateTime(d.year, d.month), d),
    InsightRange('last_month', 'Geçen ay', DateTime(d.year, d.month - 1),
        DateTime(d.year, d.month, 0)),
    InsightRange('quarter', 'Son 3 ay', DateTime(d.year, d.month - 2), d),
    InsightRange('year', 'Bu yıl', DateTime(d.year), d),
    const InsightRange('all', 'Tümü', null, null),
  ];
}

/// Varsayilan KPI donemi: ayin ilk 5 gunu "Bu ay" neredeyse bostur, gecen ay.
String defaultInsightRange(DateTime today) =>
    today.day <= 5 ? 'last_month' : 'month';

/// Donem aciklamasi: "Bu ay (1–3 Kasım 2026)", "Tümü (tüm kayıtlar)".
String rangeCaption(InsightRange r, DateTime today) {
  final f = r.from, t = r.to;
  if (f == null || t == null) return '${r.label} (tüm kayıtlar)';
  final m = _months[t.month - 1];
  final span = f.year == t.year && f.month == t.month
      ? '${f.day}–${t.day} $m ${t.year}'
      : '${f.day} ${_months[f.month - 1]}${f.year == t.year ? '' : ' ${f.year}'} – ${t.day} $m ${t.year}';
  return '${r.label} ($span)';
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
  if (v['closed'] != true) {
    return (
      label: 'Devam ediyor (ay sonunda kesinleşir)',
      tone: VatTone.open,
      amount: payable,
      remaining: remaining
    );
  }
  if (remaining > 0.005) {
    final when = due == null ? '' : ' · son gün ${dayText(due)}';
    final draft = v['draft_id'] != null;
    return (
      label: late
          ? 'Gecikti$when'
          : draft
              ? 'Onay bekliyor$when'
              : 'Ödenecek$when',
      tone: late ? VatTone.overdue : VatTone.due,
      amount: remaining,
      remaining: remaining
    );
  }
  if (payable > 0.005) {
    return (label: 'Ödendi', tone: VatTone.paid, amount: payable, remaining: 0);
  }
  final carry = _n(v['carry_out']);
  if (carry > 0.005) {
    return (
      label: 'Sonraki aya devreden ${money(carry, currency: 'TRY')}',
      tone: VatTone.none,
      amount: 0,
      remaining: 0
    );
  }
  return (
    label: 'Ödenecek KDV yok',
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
  String get shortDate =>
      '${date.day} ${_months[date.month - 1].substring(0, 3)}';
}
