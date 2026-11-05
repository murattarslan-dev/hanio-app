import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/expense_math.dart';

void main() {
  test('genel gider: KDV ve stopajli toplam (API ile ayni)', () {
    final t = expenseTotal(base: 10000, vatRate: 20, withholding: 2000);
    expect(t.vat, 2000);
    expect(t.total, 10000);
    expect(expenseTotal(base: 99.99, vatRate: 10).total, 109.99);
  });

  test('maas: net ve isveren maliyeti', () {
    expect(
        payrollNet(
            gross: 30000,
            sgkEmployee: 4200,
            unemploymentEmployee: 300,
            incomeTax: 2500,
            stampTax: 100,
            otherDeduction: 900),
        22000);
    expect(
        employerCost(
            gross: 30000, sgkEmployer: 4950, unemploymentEmployer: 600),
        35550);
  });

  test('donem: maas ayin 15ine kadar gecen ay, vergi hep gecen ay', () {
    expect(defaultPeriod('payroll', DateTime(2026, 11, 3)), DateTime(2026, 10));
    expect(
        defaultPeriod('payroll', DateTime(2026, 11, 28)), DateTime(2026, 11));
    expect(defaultPeriod('tax', DateTime(2026, 1, 28)), DateTime(2025, 12));
    final opts = periodOptions(DateTime(2026, 1, 10));
    expect(opts.first, DateTime(2026, 2));
    expect(opts[1], DateTime(2026, 1));
    expect(opts.last, DateTime(2025, 2));
    expect(periodLabel(DateTime(2026, 10)), 'Ekim 2026');
    expect(periodText('2026-10-01T00:00:00Z'), 'Ekim 2026');
    expect(periodText(null), '');
    expect(periodParam(DateTime(2026, 3)), '2026-03');
  });

  test('satir adi: cari, maas, vergi, kategori', () {
    expect(paymentPartyLabel({'customer_name': 'Acme'}), 'Acme');
    expect(
        paymentPartyLabel({
          'expense_kind': 'payroll',
          'employee_name': 'Ali',
          'period': '2026-10-01T00:00:00Z'
        }),
        'Maaş · Ali · Ekim 2026');
    expect(paymentPartyLabel({'expense_kind': 'tax', 'tax_type': 'sgk'}),
        'SGK primi');
    expect(paymentPartyLabel({'expense_kind': 'expense', 'category': 'Kira'}),
        'Kira');
    expect(paymentPartyLabel({}), '');
  });

  test('KPI donemleri ve kirilim', () {
    final r = insightRanges(DateTime(2026, 3, 15));
    expect(r.first.from, DateTime(2026, 3));
    final last = r.firstWhere((x) => x.key == 'last_month');
    expect(last.from, DateTime(2026, 2));
    expect(last.to, DateTime(2026, 2, 28));
    expect(r.firstWhere((x) => x.key == 'quarter').from, DateTime(2026, 1));
    expect(r.last.from, isNull);
    final lines = BreakdownLine.listOf([
      {'label': 'Kira', 'amount': 1000, 'share': 62.5, 'count': 2},
      'bozuk',
    ]);
    expect(lines.single.label, 'Kira');
    expect(lines.single.share, 62.5);
  });

  test('tahmin satiri: ayristirma ve form turu', () {
    final l = ForecastEntry.listOf([
      {
        'date': '2026-11-05',
        'label': 'Kira',
        'direction': 'out',
        'kind': 'expense',
        'amount': 30000,
        'category': 'Kira'
      },
      {
        'date': '2026-11-03',
        'label': 'Maaş · Ali',
        'direction': 'out',
        'kind': 'payroll',
        'amount': 40000
      },
      {
        'date': '2026-11-28',
        'label': 'Acme',
        'direction': 'in',
        'kind': 'partner',
        'amount': 1000,
        'customer_id': 'c1'
      },
      {'date': 'bozuk'},
    ]);
    expect(l.length, 3);
    expect(l.first.shortDate, '5 Kas');
    expect(l.first.formKind, 'expense');
    expect(l[1].formKind, 'payroll');
    expect(l[2].incoming, isTrue);
    expect(l[2].formKind, 'partner');
  });

  test('tahminden gider tabani: son kaydin KDV ve stopaj orani', () {
    // Kira: KDV yok, %20 stopaj -> 24000 = taban x 0,8.
    final kira = expenseBaseFromTotal(24000, vatRate: 0, withholdingRate: 20);
    expect(kira.base, 30000);
    expect(kira.withholding, 6000);
    expect(
        expenseTotal(base: 30000, vatRate: 0, withholding: 6000).total, 24000);
    // Elektrik: %20 KDV.
    expect(expenseBaseFromTotal(1200, vatRate: 20).base, 1000);
    expect(expenseBaseFromTotal(0, vatRate: 20).base, 0);
  });

  test('KPI donemi: ayin ilk 5 gunu gecen ay; aciklama', () {
    expect(defaultInsightRange(DateTime(2026, 11, 1)), 'last_month');
    expect(defaultInsightRange(DateTime(2026, 11, 5)), 'last_month');
    expect(defaultInsightRange(DateTime(2026, 11, 6)), 'month');
    final rs = insightRanges(DateTime(2026, 11, 3));
    expect(
        rangeCaption(rs[0], DateTime(2026, 11, 3)), 'Bu ay (1–3 Kasım 2026)');
    expect(rangeCaption(rs[1], DateTime(2026, 11, 3)),
        'Geçen ay (1–31 Ekim 2026)');
    expect(rangeCaption(rs[2], DateTime(2026, 11, 3)),
        'Son 3 ay (1 Eylül – 3 Kasım 2026)');
    expect(rangeCaption(rs.last, DateTime(2026, 11, 3)), 'Tümü (tüm kayıtlar)');
  });

  test('bos kartlar: tahmini vergi ve KDV verisi', () {
    expect(
        estimateHasData({
          'totals': {'income': 0, 'cost': 0}
        }),
        isFalse);
    expect(
        estimateHasData({
          'totals': {'income': 10, 'cost': 0}
        }),
        isTrue);
    expect(
        vatHasData({
          'periods': [
            {'output': 0, 'input': 0, 'payable': 0, 'paid': 0}
          ]
        }),
        isFalse);
    expect(
        vatHasData({
          'periods': [
            {'output': 0, 'input': 50}
          ]
        }),
        isTrue);
  });

  test('KDV donem durumu: taslaksiz kapanmis ay "Odenecek", gecikme', () {
    final today = DateTime(2026, 11, 3);
    Map<String, dynamic> p(
            {bool closed = true,
            double payable = 48776.02,
            double paid = 0,
            String? draft,
            double carry = 0,
            String due = '2026-11-28'}) =>
        {
          'closed': closed,
          'payable': payable,
          'paid': paid,
          if (draft != null) 'draft_id': draft,
          'carry_out': carry,
          'due_date': due,
        };
    // Eski hata: kapanmis ay + kalan + taslak yok -> "odenecek yok" deniyordu.
    final noDraft = vatPeriodStatus(p(), today);
    expect(noDraft.label, 'Ödenecek · son gün 28.11.2026');
    expect(noDraft.tone, VatTone.due);
    expect(noDraft.amount, 48776.02);
    expect(vatPeriodStatus(p(draft: 'd1'), today).label,
        'Onay bekliyor · son gün 28.11.2026');
    final late = vatPeriodStatus(p(draft: 'd1', due: '2026-10-28'), today);
    expect(late.tone, VatTone.overdue);
    expect(late.label, startsWith('Gecikti'));
    expect(vatPeriodStatus(p(paid: 48776.02), today).tone, VatTone.paid);
    expect(vatPeriodStatus(p(payable: 0, carry: 1500), today).label,
        'Sonraki aya devreden 1.500,00 TRY');
    expect(vatPeriodStatus(p(payable: 0), today).label, 'Ödenecek KDV yok');
    expect(vatPeriodStatus(p(closed: false), today).tone, VatTone.open);
  });

  test('bordro kopyalama ve tahmin satiri alanlari', () {
    final c = payrollCopy({
      'gross_salary': 30000,
      'sgk_employee': '4200',
      'income_tax': 2500.004,
    });
    expect(c['gross_salary'], 30000);
    expect(c['sgk_employee'], 4200);
    expect(c['income_tax'], 2500);
    expect(c['stamp_tax'], 0);
    final f = ForecastEntry.fromJson({
      'date': '2026-11-05',
      'key': 'cat:out:kira',
      'label': 'Kira',
      'direction': 'out',
      'kind': 'expense',
      'amount': 24000,
      'category': 'Kira',
      'vat_rate': 0,
      'withholding_rate': 20,
    })!;
    expect(f.key, 'cat:out:kira');
    expect(f.withholdingRate, 20);
    final back = ForecastEntry.fromJson(f.toJson())!;
    expect(back.key, f.key);
    expect(back.date, f.date);
    expect(back.vatRate, 0);
    expect(back.category, 'Kira');
  });

  test('kirilim satiri API anahtarini tasir', () {
    final l = BreakdownLine.listOf([
      {
        'key': 'cat:kira',
        'label': 'Kira',
        'amount': 10,
        'share': 50,
        'count': 1
      }
    ]);
    expect(l.single.key, 'cat:kira');
  });
}
