import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/payment_filter_labels.dart';
import 'package:hanio_app/features/payments/logic/check_lifecycle.dart';
import 'package:hanio_app/features/payments/logic/collection_rules.dart';
import 'package:hanio_app/features/payments/logic/payment_filter.dart';
import 'package:hanio_app/features/payments/logic/payment_rules.dart';

void main() {
  group('PaymentFilter', () {
    test('sorgu parametreleri ve aktif filtre sayisi', () {
      const empty = PaymentFilter();
      expect(empty.query(), isEmpty);
      expect(empty.activeCount, 0);

      final f = PaymentFilter(
          q: ' THS ',
          direction: 'in',
          status: 'cancelled',
          from: DateTime(2026, 10, 1),
          to: DateTime(2026, 10, 30),
          unallocated: true);
      expect(f.query(), {
        'q': 'THS',
        'direction': 'in',
        'status': 'cancelled',
        'from': '2026-10-01',
        'to': '2026-10-30',
        'unallocated': '1',
      });
      expect(f.activeCount, 4); // yon, durum, tarih, acikta
      expect(f.copyWith(status: () => null).status, isNull);
      expect(f.copyWith(q: 'x').direction, 'in');
    });

    test('bugun filtresi ayni gunu verir', () {
      final f = PaymentFilter.today(DateTime(2026, 10, 30, 15, 20));
      expect(f.query(), {'from': '2026-10-30', 'to': '2026-10-30'});
      expect(f, PaymentFilter.today(DateTime(2026, 10, 30, 9)));
    });
  });

  group('payment rules', () {
    test('baslik, acikta tutar, iptal', () {
      expect(paymentTitle({'code': 'THS-0007'}), 'THS-0007');
      expect(paymentTitle({'direction': 'out'}), 'Ödeme');
      expect(hasUnallocated({'status': 'cleared', 'unallocated_amount': 250}),
          isTrue);
      expect(hasUnallocated({'status': 'cancelled', 'unallocated_amount': 250}),
          isFalse);
      expect(isVoided({'status': 'bounced'}), isTrue);
      expect(isVoided({'status': 'cleared'}), isFalse);
    });

    test('idempotency anahtari 32 hex', () {
      final k = newIdempotencyKey(Random(1));
      expect(k, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(newIdempotencyKey(), isNot(newIdempotencyKey()));
    });

    test('makbuz metni: dagitim, avans ve iptal', () {
      final text = receiptShareText({
        'code': 'THS-0012',
        'direction': 'in',
        'method': 'eft',
        'amount': 1500,
        'currency': 'TRY',
        'received_at': '2026-10-30T00:00:00Z',
        'status': 'cleared',
        'unallocated_amount': 500,
        'allocations': [
          {
            'order_code': 'ORD-0042',
            'seq': 1,
            'amount': 1000,
            'order_currency': 'TRY'
          }
        ],
      }, companyName: 'Alfa Dağıtım');
      expect(text, contains('Tahsilat makbuzu'));
      expect(text, contains('No: THS-0012'));
      expect(text, contains('Tarih: 30.10.2026'));
      expect(text, contains('Tutar: 1.500,00 TRY (Havale/EFT)'));
      expect(text, contains('- ORD-0042 / 1. taksit: 1.000,00 TRY'));
      expect(text, contains('Avans: 500,00 TRY'));
      expect(text.trim().endsWith('Alfa Dağıtım'), isTrue);
      expect(receiptShareText({'status': 'cancelled', 'amount': 1}),
          contains('iptal edilmiştir'));
    });
  });

  group('check lifecycle', () {
    test('hesap gerektiren aksiyonlar ve onay metinleri', () {
      expect(checkActionNeedsAccount('deposit'), isTrue);
      expect(checkActionNeedsAccount('collect'), isTrue);
      expect(checkActionNeedsAccount('bounce'), isFalse);
      expect(checkActionConfirm('bounce'), contains('yeniden borçlanır'));
      expect(checkActionConfirm('bounce', endorsed: true),
          contains('tedarikçiye borcunuz'));
      // Geri donussuz aksiyonlar bunu acikca soyler.
      for (final a in ['collect', 'bounce']) {
        expect(checkActionConfirm(a), contains('geri alınamaz'));
      }
      expect(checkActionConfirm('bounce', endorsed: true),
          contains('geri alınamaz'));
      // Dugmeler durum degil eylem adidir.
      expect(checkActionLabels['collect'], 'Tahsil edildi olarak işaretle');
      expect(checkActionLabels['bounce'], 'Karşılıksız olarak işaretle');
      for (final a in checkActionLabels.keys) {
        expect(checkActionConfirm(a), isNotEmpty);
      }
    });
  });

  group('collection rules', () {
    test('metinler', () {
      expect(overdueText(12), '12 gün gecikmiş');
      expect(overdueText(0), 'Vadesi gelmedi');
      expect(promiseText({'date': '2026-11-06', 'amount': 5000}),
          'Söz: 06.11.2026 · 5.000,00 TRY');
    });

    test('soz dogrulamasi API kuraliyla ayni', () {
      final today = DateTime(2026, 10, 30, 18);
      expect(validatePromise(null, 10, today), 'Söz tarihi seç');
      expect(validatePromise(DateTime(2026, 10, 29), 10, today),
          'Söz tarihi geçmişte olamaz');
      expect(validatePromise(DateTime(2026, 10, 30), 0, today), 'Tutar gir');
      expect(validatePromise(DateTime(2026, 10, 30), 10, today), isNull);
    });
  });

  test('taslak son gun: kalan / gecikti', () {
    final t = DateTime(2026, 11, 3);
    expect(draftDaysLeft('2026-11-28T00:00:00Z', t), 25);
    expect(draftDueText(draftDaysLeft('2026-11-03', t)), ' · bugün');
    expect(draftDueText(draftDaysLeft('2026-10-28', t)), ' · 6 gün gecikti');
    expect(draftDueText(null), '');
  });

  test('liste filtresi: rota sorgusu, API sorgusu ve etiketler', () {
    final f = PaymentFilter.fromQuery({
      'kind': 'payroll',
      'employee': 'u7',
      'employee_name': 'Ayşe Kaya',
    });
    expect(f.query(), {'expense_kind': 'payroll', 'employee_id': 'u7'});
    expect(activeFilterLabels(f), ['Maaş', 'Ayşe Kaya']);
    final t = PaymentFilter.fromQuery(
        {'kind': 'tax', 'tax': 'sgk', 'period': '2026-10'});
    expect(t.query(),
        {'expense_kind': 'tax', 'tax_type': 'sgk', 'period': '2026-10'});
    expect(activeFilterLabels(t),
        ['Vergi / SGK ödemesi', 'SGK primi', 'Ekim 2026']);
    expect(t.activeCount, 3);
    const c = PaymentFilter(category: '  Kira ', direction: 'out');
    expect(c.query()['category'], 'Kira');
    expect(activeFilterLabels(c), ['Kategori: Kira']);
    expect(
        activeFilterLabels(const PaymentFilter(expenseKind: 'any')), isEmpty);
  });
}
