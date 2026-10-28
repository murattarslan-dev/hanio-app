import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/payment_plan.dart';

void main() {
  final oct3 = DateTime(2026, 10, 3, 14, 30);

  group('tek cekim', () {
    test('tek taksit, vade siparis tarihi (+1 ay degil)', () {
      final p = PaymentPlan(mode: PayMode.single, orderDate: oct3, total: 1200);
      expect(p.entries.length, 1);
      expect(p.entries.single.due, DateTime(2026, 10, 3));
      expect(p.entries.single.amount, 1200);
      expect(p.error, isNull);
    });

    test('vade secilebilir; tutar her zaman toplam', () {
      final p = PaymentPlan(
        mode: PayMode.single,
        orderDate: oct3,
        total: 1200,
        firstDue: DateTime(2026, 10, 20),
        amountOverrides: const {0: 50},
      );
      expect(p.entries.single.due, DateTime(2026, 10, 20));
      expect(p.entries.single.amount, 1200);
    });
  });

  group('vadeli', () {
    test('varsayilan: ilk vade +1 ay, her ay ayni gun, esit tutar', () {
      final p = PaymentPlan(
          mode: PayMode.installments, orderDate: oct3, total: 900, count: 3);
      expect(p.entries.map((e) => e.due),
          [DateTime(2026, 11, 3), DateTime(2026, 12, 3), DateTime(2027, 1, 3)]);
      expect(p.entries.map((e) => e.amount), [300, 300, 300]);
    });

    test(
        'ilk odeme gunu secilince sonrakiler o gune duser (ayin 3u zorunlu degil)',
        () {
      final p = PaymentPlan(
        mode: PayMode.installments,
        orderDate: oct3,
        total: 900,
        count: 3,
        firstDue: DateTime(2026, 10, 15),
      );
      expect(p.entries.map((e) => e.due), [
        DateTime(2026, 10, 15),
        DateTime(2026, 11, 15),
        DateTime(2026, 12, 15)
      ]);
    });

    test('ay sonu: 31 Ocak -> 28 Subat, 31 Mart', () {
      final p = PaymentPlan(
          mode: PayMode.installments,
          orderDate: oct3,
          total: 3,
          count: 3,
          firstDue: DateTime(2027, 1, 31));
      expect(p.entries.map((e) => e.due), [
        DateTime(2027, 1, 31),
        DateTime(2027, 2, 28),
        DateTime(2027, 3, 31)
      ]);
      expect(PaymentPlan.addMonths(DateTime(2028, 1, 31), 1),
          DateTime(2028, 2, 29)); // artik yil
      expect(PaymentPlan.addMonths(DateTime(2026, 11, 30), 2),
          DateTime(2027, 1, 30)); // yil devri
    });

    test('kurus farki son taksite', () {
      final p = PaymentPlan(
          mode: PayMode.installments, orderDate: oct3, total: 100, count: 3);
      expect(p.entries.map((e) => e.amount), [33.33, 33.33, 33.34]);
      expect(p.balanced, isTrue);
    });

    test('tek taksitin tarihi elle degisir, digerleri ayni kalir', () {
      final p = PaymentPlan(
        mode: PayMode.installments,
        orderDate: oct3,
        total: 900,
        count: 3,
        dueOverrides: {1: DateTime(2026, 12, 20)},
      );
      expect(p.entries.map((e) => e.due), [
        DateTime(2026, 11, 3),
        DateTime(2026, 12, 20),
        DateTime(2027, 1, 3)
      ]);
      expect(p.entries[1].customDate, isTrue);
    });

    test('elle girilen tutar sabit, kalan digerlerine esit dagilir', () {
      final p = PaymentPlan(
        mode: PayMode.installments,
        orderDate: oct3,
        total: 1000,
        count: 3,
        amountOverrides: const {0: 400},
      );
      expect(p.entries.map((e) => e.amount), [400, 300, 300]);
      expect(p.entries.first.customAmount, isTrue);
      expect(p.error, isNull);
    });

    test('tum tutarlar elle ve toplam tutmuyorsa hata', () {
      final p = PaymentPlan(
        mode: PayMode.installments,
        orderDate: oct3,
        total: 1000,
        count: 2,
        amountOverrides: const {0: 400, 1: 500},
      );
      expect(p.balanced, isFalse);
      expect(p.error, contains('eşit olmalı'));
    });

    test('elle tutarlar toplami asarsa hata', () {
      final p = PaymentPlan(
        mode: PayMode.installments,
        orderDate: oct3,
        total: 1000,
        count: 3,
        amountOverrides: const {0: 900, 1: 300},
      );
      expect(p.error, contains('aşıyor'));
    });

    test('tarih sirasi bozulursa hata', () {
      final p = PaymentPlan(
        mode: PayMode.installments,
        orderDate: oct3,
        total: 900,
        count: 3,
        dueOverrides: {2: DateTime(2026, 11, 1)},
      );
      expect(p.error, contains('3. taksit'));
    });

    test('taksit sayisi azalinca disarida kalan elle tutarlar yok sayilir', () {
      final p = PaymentPlan(
        mode: PayMode.installments,
        orderDate: oct3,
        total: 600,
        count: 2,
        amountOverrides: const {2: 100},
      );
      expect(p.entries.map((e) => e.amount), [300, 300]);
    });
  });
}
