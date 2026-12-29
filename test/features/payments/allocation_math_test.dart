import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/allocation_math.dart';

const _try = (currency: 'TRY', fx: 1.0);
MoneyUnit _usd(double fx) => (currency: 'USD', fx: fx);
MoneyUnit _eur(double fx) => (currency: 'EUR', fx: fx);
OpenInstallment _i(MoneyUnit u, double remaining) =>
    (unit: u, remaining: remaining);

void main() {
  group('distributeAmount', () {
    test('ayni para biriminde kur uygulanmaz', () {
      expect(distributeAmount(1500, _try, [_i(_try, 1000), _i(_try, 800)]),
          [1000, 500]);
      // Kurlar farkli (hatta bilinmiyor) olsa da USD -> USD birebir.
      expect(
          distributeAmount(70, _usd(42), [_i(_usd(38), 50), _i(_usd(0), 50)]),
          [50, 20]);
    });

    test('USD tahsilat TRY taksitlere', () {
      expect(distributeAmount(200, _usd(30), [_i(_try, 6600)]), [6000]);
      expect(distributeAmount(200, _usd(40), [_i(_try, 6600)]), [6600]);
      // 200 USD = 8.000 TRY: ilk taksit 6.600 (165 USD), kalan 35 USD = 1.400.
      expect(distributeAmount(200, _usd(40), [_i(_try, 6600), _i(_try, 6600)]),
          [6600, 1400]);
    });

    test('TRY tahsilat USD taksite siparisin kuruyla', () {
      expect(distributeAmount(1000, _try, [_i(_usd(40), 50)]), [25]);
      expect(distributeAmount(5000, _try, [_i(_usd(40), 50)]), [50]);
    });

    test('EUR -> USD capraz kur', () {
      expect(distributeAmount(100, _eur(50), [_i(_usd(40), 200)]), [125]);
      expect(distributeAmount(100, _eur(50), [_i(_usd(40), 80)]), [80]);
    });

    test('karisik taksitler ve artan tutar', () {
      // 300 USD @40: 1.000 TRY (25), 100 USD (100), 50 EUR @50 (62,5) -> 112,5 artar.
      final insts = [_i(_try, 1000), _i(_usd(38), 100), _i(_eur(50), 50)];
      expect(distributeAmount(300, _usd(40), insts), [1000, 100, 50]);
      expect(allocatedTotal(_usd(40), insts, [1000, 100, 50]), 187.5);
      // Kismi: 150 USD -> 25 + 100, kalan 25 USD = 20 EUR.
      expect(distributeAmount(150, _usd(40), insts), [1000, 100, 20]);
    });

    test('kurus yuvarlamasi tutari asarsa satir bir kurus asagi alinir', () {
      // 100,30 / 40 = 2,5075 -> 2,51 USD = 100,40 TRY > 100,30.
      expect(distributeAmount(100.30, _try, [_i(_usd(40), 50)]), [2.50]);
      // 0,10 TRY bir USD kurusuna yetmez.
      expect(distributeAmount(0.10, _try, [_i(_usd(40), 50)]), [0]);
    });

    test('kapanmis taksit atlanir, tutar 0 ise dagitim yok', () {
      expect(distributeAmount(50, _try, [_i(_try, 0), _i(_try, 80)]), [0, 50]);
      expect(distributeAmount(0, _try, [_i(_try, 80)]), [0]);
    });

    test('kuru bilinmeyen taksitte durur (vade sirasi API\'ye kalir)', () {
      expect(
          distributeAmount(
              900, _try, [_i(_try, 100), _i(_usd(0), 50), _i(_try, 500)]),
          [100, 0, 0]);
      expect(distributeAmount(200, _usd(0), [_i(_try, 6600)]), [0]);
    });

    test('uretilen dagitim her zaman API denetiminden gecer', () {
      final rnd = Random(7);
      double cents(int max) => (rnd.nextInt(max) + 1) / 100;
      MoneyUnit unit() => [
            _try,
            _usd(30 + cents(2000)),
            _eur(35 + cents(2500)),
          ][rnd.nextInt(3)];
      for (var n = 0; n < 5000; n++) {
        final pay = unit();
        final amount = cents(n.isEven ? 1000 : 2000000);
        final insts = [
          for (var k = 0; k <= rnd.nextInt(5); k++) _i(unit(), cents(1000000))
        ];
        final parts = distributeAmount(amount, pay, insts);
        final total = allocatedTotal(pay, insts, parts)!;
        final why = '$amount $pay $insts -> $parts = $total';
        expect(total, lessThanOrEqualTo(amount + 0.005), reason: why);
        for (var k = 0; k < insts.length; k++) {
          expect(parts[k], lessThanOrEqualTo(insts[k].remaining), reason: why);
        }
        // Yeterince buyuk taksitte dagitilmayan, taksitin bir kurusunu gecmez.
        final one = _i(unit(), 1e9);
        final rest = amount -
            allocatedTotal(pay, [one], distributeAmount(amount, pay, [one]))!;
        expect(rest, lessThan(0.01 * one.unit.fx / pay.fx + 0.011),
            reason: '$amount $pay $one');
      }
    });
  });

  group('allocatedTotal', () {
    test('tahsilat para birimine cevrilir, bos satir sayilmaz', () {
      final insts = [_i(_try, 6600), _i(_usd(38), 100)];
      expect(allocatedTotal(_usd(40), insts, [6600, 0]), 165);
      expect(allocatedTotal(_usd(40), insts, [6600, 35]), 200);
      expect(allocatedTotal(_usd(30), insts, [6600, 0]), 220);
      expect(allocatedTotal(_usd(40), insts, [0, 0]), 0);
    });

    test('dolu satirin kuru bilinmiyorsa null', () {
      final insts = [_i(_try, 100), _i(_usd(0), 100)];
      expect(allocatedTotal(_try, insts, [100, 5]), isNull);
      expect(allocatedTotal(_try, insts, [100, 0]), 100);
    });

    test('tolerans API ile ayni: 0,01', () {
      expect(allocationExceeds(100.01, 100), isFalse);
      expect(allocationExceeds(100.02, 100), isTrue);
    });
  });

  test('moneyUnitOf: kur alani, eski API ve gecersiz deger', () {
    expect(moneyUnitOf({'currency': 'USD', 'fx_rate_to_try': 40}), _usd(40));
    expect(moneyUnitOf({'currency': 'USD'}), _usd(0));
    expect(moneyUnitOf({'currency': 'TRY'}), _try);
    expect(moneyUnitOf({}), _try);
    // API: siparisin kuru bos/0 ise 1 kabul edilir.
    expect(moneyUnitOf({'currency': 'USD', 'fx_rate_to_try': 0}), _usd(1));
  });

  test(
      'notesUnit: farkli kurlarda tutar agirlikli ortalama (API endorsementFx)',
      () {
    Map<String, dynamic> n(num fx, [num? amount]) => {
          'currency': 'USD',
          'fx_rate_to_try': fx,
          if (amount != null) 'amount': amount
        };
    expect(notesUnit([n(35), n(35)]), _usd(35));
    // 1000 x 30 + 500 x 40 = 50.000 TRY / 1500 USD = 33,333333.
    expect(notesUnit([n(30, 1000), n(40, 500)]), _usd(33.333333));
    // Tutar yoksa ya da bir kur bilinmiyorsa bilinmiyor.
    expect(notesUnit([n(35), n(36)]), _usd(0));
    expect(
        notesUnit([
          n(30, 1000),
          {'currency': 'USD', 'amount': 500}
        ]),
        _usd(0));
  });
}
