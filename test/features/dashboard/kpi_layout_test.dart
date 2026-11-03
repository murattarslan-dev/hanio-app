import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/dashboard/logic/kpi_format.dart';
import 'package:hanio_app/features/dashboard/logic/kpi_layout.dart';

void main() {
  test('soldReturnedNote satilan ve geri alinan adet', () {
    expect(soldReturnedNote(64, 3), '64 satış · 3 iade');
    expect(soldReturnedNote(12, 0), '12 satış');
    expect(soldReturnedNote(2.5, 0.5), '2,5 satış · 0,5 iade');
  });

  group('packKpiGrid', () {
    test('2 sutunda genis ve buyuk kartlar tam satir kaplar', () {
      final p = packKpiGrid(const [
        KpiSlot('a', KpiSize.w),
        KpiSlot('b', KpiSize.s),
        KpiSlot('c', KpiSize.s),
        KpiSlot('d', KpiSize.l),
      ], 2);
      expect([for (final x in p) (x.row, x.col)],
          [(0, 0), (1, 0), (1, 1), (2, 0)]);
      expect(kpiGridRows(p), 4);
    });

    test('dar kart geride kalan boslugu doldurur (dense)', () {
      // 4 sutun, sira L, S, W, S: W (0,2)'ye sigmaz (S orada), alt satira iner;
      // son S ise ust satirdaki bos (0,3) hucresine yerlesir.
      final p = packKpiGrid(const [
        KpiSlot('l', KpiSize.l),
        KpiSlot('s1', KpiSize.s),
        KpiSlot('w', KpiSize.w),
        KpiSlot('s2', KpiSize.s),
      ], 4);
      final pos = {for (final x in p) x.slot.id: (x.row, x.col)};
      expect(pos['l'], (0, 0));
      expect(pos['s1'], (0, 2));
      expect(pos['w'], (1, 2));
      expect(pos['s2'], (0, 3));
      expect(kpiGridRows(p), 2);
    });

    test('tek sutunda genis kart kirpilir', () {
      final p = packKpiGrid(const [KpiSlot('a', KpiSize.l)], 1);
      expect(p.single.width, 1);
      expect(p.single.height, 2);
    });

    test('bos duzen 0 satir', () {
      expect(kpiGridRows(packKpiGrid(const [], 2)), 0);
    });
  });

  group('sanitizeKpiLayout', () {
    const allowed = {
      'a': [KpiSize.s, KpiSize.w],
      'b': [KpiSize.l],
    };

    test('bilinmeyen, tekrar eden ve bozuk kayitlari atar', () {
      final out = sanitizeKpiLayout([
        {'id': 'a', 'size': 'W'},
        {'id': 'x', 'size': 'S'},
        {'id': 'a', 'size': 'S'},
        'bozuk',
        {'id': 'b', 'size': 'L'},
      ], allowed);
      expect(out, const [KpiSlot('a', KpiSize.w), KpiSlot('b', KpiSize.l)]);
    });

    test('desteklenmeyen boyut varsayilana cekilir', () {
      final out = sanitizeKpiLayout([
        {'id': 'b', 'size': 'S'},
        {'id': 'a', 'size': '??'},
      ], allowed);
      expect(out, const [KpiSlot('b', KpiSize.l), KpiSlot('a', KpiSize.s)]);
    });

    test('liste degilse bos', () {
      expect(sanitizeKpiLayout(null, allowed), isEmpty);
    });
  });

  group('duzen islemleri', () {
    const base = [
      KpiSlot('a', KpiSize.s),
      KpiSlot('b', KpiSize.w),
      KpiSlot('c', KpiSize.l)
    ];

    test('tasima', () {
      expect(moveKpiSlot(base, 0, 2).map((e) => e.id), ['b', 'c', 'a']);
      expect(moveKpiSlot(base, 2, 0).map((e) => e.id), ['c', 'a', 'b']);
      expect(moveKpiSlot(base, 0, 9), base);
    });

    test('boyut dongusu', () {
      final out =
          cycleKpiSize(base, 'a', const [KpiSize.s, KpiSize.w, KpiSize.l]);
      expect(out.first.size, KpiSize.w);
      final back = cycleKpiSize([const KpiSlot('a', KpiSize.l)], 'a',
          const [KpiSize.s, KpiSize.w, KpiSize.l]);
      expect(back.first.size, KpiSize.s);
      expect(cycleKpiSize(base, 'c', const [KpiSize.l]), base);
    });

    test('ekleme tekildir, cikarma', () {
      expect(addKpiSlot(base, const KpiSlot('a', KpiSize.l)), base);
      expect(addKpiSlot(base, const KpiSlot('d', KpiSize.s)).length, 4);
      expect(removeKpiSlot(base, 'b').map((e) => e.id), ['a', 'c']);
    });
  });

  group('kpi_format', () {
    test('moneyShort', () {
      expect(moneyShort(0), '0 TRY');
      expect(moneyShort(9850), '9.850 TRY');
      expect(moneyShort(12340), '12,3 B TRY');
      expect(moneyShort(100000), '100 B TRY');
      expect(moneyShort(1234567), '1,23 Mn TRY');
      expect(moneyShort(2500000000), '2,5 Mr TRY');
      expect(moneyShort(-15000), '-15 B TRY');
      expect(moneyShortCur(12500, 'USD'), '12,5 B USD');
      expect(moneyShortCur(500, 'TRY'), '500 TRY');
      expect(numShort(12400), '12,4 B');
      expect(numShort(980), '980');
    });

    test('shortDate / daysSince', () {
      expect(shortDate('2026-10-15T00:00:00'), '15 Eki');
      expect(shortDate(null), '');
      expect(
          daysSince('2026-08-16T10:00:00', now: DateTime(2026, 10, 15, 9)), 60);
      expect(daysSince('2026-10-20', now: DateTime(2026, 10, 15)), -5);
    });

    test('pctDelta', () {
      expect(pctDelta(120, 100), ('+%20', true));
      expect(pctDelta(50, 100), ('-%50', false));
      expect(pctDelta(10, 0), isNull);
      expect(pctDelta(100, 100), ('+%0', true));
    });

    test('cumulative', () {
      expect(cumulative([1, 0, 2.5]), [1, 1, 3.5]);
      expect(cumulative([]), isEmpty);
    });

    test('trUpper', () {
      expect(trUpper('Gecikmiş alacak'), 'GECİKMİŞ ALACAK');
      expect(trUpper('Kısmi ödeme'), 'KISMİ ÖDEME');
    });

    test('pct', () {
      expect(pct(0.425), '%43');
      expect(pct(null), '%0');
    });
  });
}
