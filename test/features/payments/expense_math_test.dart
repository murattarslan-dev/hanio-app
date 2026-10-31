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
}
