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
  const BreakdownLine(this.label, this.amount, this.share, this.count);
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
    );
  }

  static List<ForecastEntry> listOf(dynamic v) => [
        for (final e in (v as List?) ?? const [])
          if (e is Map)
            if (ForecastEntry.fromJson(Map<String, dynamic>.from(e))
                case final f?)
              f,
      ];

  /// Formun on doldurma turu: kategori -> gider/gelir, cari -> partner.
  String get formKind => switch (kind) {
        'payroll' || 'tax' || 'expense' || 'income' => kind,
        _ => 'partner',
      };

  /// "12 Kas" (ay kisaltmasi).
  String get shortDate =>
      '${date.day} ${_months[date.month - 1].substring(0, 3)}';
}
