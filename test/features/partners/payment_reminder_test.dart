import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/partners/data/partner_overdue.dart';
import 'package:hanio_app/features/partners/logic/payment_reminder.dart';

PartnerOverdueInstallment inst({
  int seq = 2,
  String due = '2026-10-01',
  double remaining = 4000,
  int days = 27,
  String code = 'ORD-0042',
}) =>
    PartnerOverdueInstallment.fromJson({
      'installment_id': 'i$seq',
      'order_id': 'o1',
      'code': code,
      'contact_id': 'c1',
      'order_date': '2026-09-01',
      'currency': 'TRY',
      'grand_total': 12000,
      'order_paid': 4000,
      'order_remaining': 8000,
      'seq': seq,
      'due_date': due,
      'amount': 4000,
      'paid_amount': 4000 - remaining,
      'remaining': remaining,
      'remaining_try': remaining,
      'days_overdue': days,
    });

void main() {
  test('tek taksit: satis + odeme bilgileri ve imza', () {
    final text = paymentReminderText(PaymentReminderInput(
      partnerName: 'Cimri Market',
      recipientName: 'Ayşe Yılmaz',
      installments: [inst()],
      senderName: 'Murat Arslan',
      companyName: 'Hanio',
    ));
    expect(text, startsWith('Merhaba Ayşe Yılmaz,'));
    expect(
        text,
        contains(
            'Hanio olarak Cimri Market adına düzenlenen ORD-0042 numaralı (01.09.2026 tarihli) siparişe'));
    expect(text, contains('Sipariş toplamı: 12.000,00 TRY'));
    expect(text, contains('Ödenen: 4.000,00 TRY'));
    expect(text, contains('Kalan: 8.000,00 TRY'));
    expect(text, contains('Vadesi geçen ödeme:\n'));
    expect(
        text,
        contains(
            '- 2. taksit · vade 01.10.2026 · 4.000,00 TRY (27 gün gecikti)'));
    expect(text, isNot(contains('Toplam gecikmiş')));
    expect(text, endsWith('İyi çalışmalar,\nMurat Arslan\nHanio'));
  });

  test('birden fazla taksit: liste + toplam; kismi odeme kalanla yazilir', () {
    final text = paymentReminderText(PaymentReminderInput(
      partnerName: 'Cimri Market',
      installments: [
        inst(seq: 1, due: '2026-09-01', remaining: 1500, days: 57),
        inst(seq: 2, due: '2026-10-01', remaining: 4000, days: 27),
      ],
    ));
    expect(text, startsWith('Merhaba,'));
    expect(text, contains('Vadesi geçen ödemeler:'));
    expect(
        text,
        contains(
            '- 1. taksit · vade 01.09.2026 · 1.500,00 TRY (57 gün gecikti)'));
    expect(
        text,
        contains(
            '- 2. taksit · vade 01.10.2026 · 4.000,00 TRY (27 gün gecikti)'));
    expect(text, contains('Toplam gecikmiş tutar: 5.500,00 TRY'));
    // Imza yok: "Iyi calismalar" ile biter, bos satir kalmaz.
    expect(text, endsWith('İyi çalışmalar'));
    expect(text, isNot(contains(' olarak ')));
  });

  test('konu: sirket + kod; kodsuz siparis genel baslik', () {
    expect(
        paymentReminderSubject(PaymentReminderInput(
            partnerName: 'X', installments: [inst()], companyName: 'Hanio')),
        'Hanio - Ödeme hatırlatması ORD-0042');
    expect(
        paymentReminderSubject(PaymentReminderInput(
            partnerName: 'X', installments: [inst(code: '')])),
        'Ödeme hatırlatması');
  });

  test('gecikme etiketi ve tarih bicimi', () {
    expect(overdueLabel(0), 'vadesi bugün');
    expect(overdueLabel(3), '3 gün gecikti');
    expect(formatDay(DateTime(2026, 1, 5)), '05.01.2026');
  });

  test('PartnerOverdue.ofOrder ayni siparisin taksitlerini verir', () {
    final o = PartnerOverdue.fromJson({
      'items': [
        {'installment_id': 'a', 'order_id': 'o1', 'seq': 1},
        {'installment_id': 'b', 'order_id': 'o2', 'seq': 1},
        {'installment_id': 'c', 'order_id': 'o1', 'seq': 2},
      ],
      'total_try': 10,
      'today': '2026-10-28',
    });
    expect(o.ofOrder('o1').map((e) => e.installmentId), ['a', 'c']);
    expect(o.totalTry, 10);
  });
}
