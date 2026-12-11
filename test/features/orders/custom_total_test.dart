import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/custom_total.dart';

// Ayni vektorler API'de: internal/modules/order/custom_total_logic_test.go.
void main() {
  group('genel iskonto dagitimi (API ile ayni)', () {
    final cases =
        <(String, List<DiscLine>, double, bool, List<double>, double)>[
      (
        'kdv dahil, farkli oranlar',
        const [DiscLine(1000, 20), DiscLine(500, 10)],
        1500,
        true,
        [142.8571, 71.4286],
        214.2857
      ),
      (
        'kdv haric',
        const [DiscLine(1000, 20), DiscLine(500, 10)],
        1200,
        false,
        [200, 100],
        300
      ),
      (
        'uc oran, kusurat',
        const [DiscLine(333.33, 20), DiscLine(166.67, 10), DiscLine(99.99, 1)],
        600,
        true,
        [41.0732, 20.5372, 12.3209],
        73.9313
      ),
      (
        'sifir matrahli kalem pay almaz',
        const [DiscLine(0, 20), DiscLine(1234.5678, 18), DiscLine(0.01, 0)],
        1000,
        true,
        [0, 387.116, 0.0031],
        387.1191
      ),
      (
        'esit kalemler, artik en buyuge',
        const [DiscLine(100, 20), DiscLine(100, 20), DiscLine(100, 20)],
        300,
        true,
        [16.6666, 16.6667, 16.6667],
        50
      ),
    ];
    for (final c in cases) {
      test(c.$1, () {
        final r = allocateGeneralDiscount(c.$2, c.$3, c.$4);
        expect(r.issue, isNull);
        expect(r.shares, c.$5);
        expect(r.discount, c.$6);
        final t = lineTotals(c.$2, r.shares);
        final res = c.$4 ? t.gross : t.net;
        expect(round2(res), c.$3);
        expect((res - c.$3).abs() < 0.0001, isTrue);
      });
    }
  });

  group('alis: fatura farki (API ile ayni)', () {
    final cases =
        <(String, List<DiscLine>, double, bool, List<double>, double)>[
      (
        'kdv dahil, farkli oranlar',
        const [DiscLine(1000, 20), DiscLine(500, 10)],
        2000,
        true,
        [-142.8571, -71.4286],
        -214.2857
      ),
      (
        'kdv haric',
        const [DiscLine(1000, 20), DiscLine(500, 10)],
        1600,
        false,
        [-66.6667, -33.3333],
        -100
      ),
      (
        'uc oran, kusurat',
        const [DiscLine(333.33, 20), DiscLine(166.67, 10), DiscLine(99.99, 1)],
        700,
        true,
        [-7.6362, -3.8182, -2.2907],
        -13.7451
      ),
      (
        'sifir matrahli kalem pay almaz',
        const [DiscLine(0, 20), DiscLine(1234.5678, 18), DiscLine(0.01, 0)],
        1500,
        true,
        [0, -36.6099, -0.0003],
        -36.6102
      ),
      (
        'esit kalemler',
        const [DiscLine(100, 20), DiscLine(100, 20), DiscLine(100, 20)],
        400,
        true,
        [-11.1111, -11.1111, -11.1111],
        -33.3333
      ),
    ];
    for (final c in cases) {
      test(c.$1, () {
        final r =
            allocateGeneralDiscount(c.$2, c.$3, c.$4, allowSurcharge: true);
        expect(r.issue, isNull);
        expect(r.shares, c.$5);
        expect(r.discount, c.$6);
        final t = lineTotals(c.$2, r.shares);
        final res = c.$4 ? t.gross : t.net;
        expect(round2(res), c.$3);
        expect((res - c.$3).abs() < 0.0001, isTrue);
      });
    }
    test('dusuk hedef iskonto, fiyatsiz kalem hata', () {
      const lines = [DiscLine(1000, 20), DiscLine(500, 10)];
      expect(
          allocateGeneralDiscount(lines, 1500, true, allowSurcharge: true)
              .discount,
          214.2857);
      expect(
          allocateGeneralDiscount(const [DiscLine(0, 20)], 100, true,
                  allowSurcharge: true)
              .issue,
          CustomTotalIssue.noBase);
    });
  });

  test('hatalar ve iskontosuz durum', () {
    const lines = [DiscLine(1000, 20), DiscLine(500, 10)];
    expect(allocateGeneralDiscount(lines, 1750.01, true).issue,
        CustomTotalIssue.tooHigh);
    expect(allocateGeneralDiscount(lines, 1500.01, false).issue,
        CustomTotalIssue.tooHigh);
    for (final v in [0.0, -5.0, 0.004]) {
      expect(allocateGeneralDiscount(lines, v, true).issue,
          CustomTotalIssue.invalid);
    }
    final same = allocateGeneralDiscount(lines, 1750, true);
    expect(same.shares, isNull);
    expect(same.issue, isNull);
    expect(same.discount, 0);
    expect(allocateGeneralDiscount(lines, 1500.004, false).shares, isNull);
  });

  test('maliyet alti kalemler', () {
    expect(belowCostLines([90, 120, 50], [100, 100, null]), [0]);
    expect(belowCostLines([100], [100]), isEmpty);
  });
}
