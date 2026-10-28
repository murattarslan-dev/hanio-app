import '../../../core/utils/format.dart';
import '../data/partner_overdue.dart';

/// "Odeme iste" sablonu: satis + gecikmis odeme bilgilerini iceren,
/// kullanicinin duzenleyip WhatsApp ya da e-postayla ilettigi metin.
/// Saf fonksiyonlar; UI/HTTP yok (test: payment_reminder_test.dart).

/// Sablonun girdisi: bir siparisin gecikmis taksitleri + taraflar.
class PaymentReminderInput {
  const PaymentReminderInput({
    required this.partnerName,
    this.recipientName = '',
    required this.installments,
    this.senderName = '',
    this.companyName = '',
  }) : assert(installments.length > 0, 'en az bir gecikmis taksit');

  /// Partner (firma/kisi) adi — siparis bu ad adina duzenlenmistir.
  final String partnerName;

  /// Mesajin muhatabi (bagli kisi); bos ise genel hitap.
  final String recipientName;

  /// Ayni siparise ait gecikmis taksitler (en eski vade once).
  final List<PartnerOverdueInstallment> installments;

  /// Gonderen temsilci ve sirketi (imza).
  final String senderName;
  final String companyName;

  PartnerOverdueInstallment get order => installments.first;
}

/// E-posta konusu: "Sirket - Odeme hatirlatmasi ORD-0042".
String paymentReminderSubject(PaymentReminderInput i) {
  final code = i.order.code;
  return [
    if (i.companyName.isNotEmpty) i.companyName,
    code.isEmpty ? 'Ödeme hatırlatması' : 'Ödeme hatırlatması $code',
  ].join(' - ');
}

/// Mesaj govdesi (WhatsApp ve e-posta ayni metni kullanir).
String paymentReminderText(PaymentReminderInput i) {
  final o = i.order;
  final cur = o.currency;
  final who =
      i.recipientName.trim().isEmpty ? '' : ' ${i.recipientName.trim()}';
  final code = o.code.isEmpty ? '' : ' ${o.code} numaralı';
  final date =
      o.orderDate == null ? '' : ' (${formatDay(o.orderDate!)} tarihli)';
  final from = i.companyName.isEmpty ? '' : '${i.companyName} olarak ';
  final totalOverdue =
      i.installments.fold<double>(0, (a, b) => a + b.remaining);

  final b = StringBuffer()
    ..writeln('Merhaba$who,')
    ..writeln()
    ..writeln('$from${i.partnerName} adına düzenlenen$code$date siparişe ait '
        'ödeme hatırlatmamızı iletiyoruz.')
    ..writeln()
    ..writeln('Sipariş toplamı: ${money(o.grandTotal, currency: cur)}')
    ..writeln('Ödenen: ${money(o.orderPaid, currency: cur)}')
    ..writeln('Kalan: ${money(o.orderRemaining, currency: cur)}')
    ..writeln()
    ..writeln(i.installments.length == 1
        ? 'Vadesi geçen ödeme:'
        : 'Vadesi geçen ödemeler:');
  for (final t in i.installments) {
    final due = t.dueDate == null ? '' : ' · vade ${formatDay(t.dueDate!)}';
    b.writeln('- ${t.seq}. taksit$due · ${money(t.remaining, currency: cur)}'
        ' (${overdueLabel(t.daysOverdue)})');
  }
  if (i.installments.length > 1) {
    b.writeln('Toplam gecikmiş tutar: ${money(totalOverdue, currency: cur)}');
  }
  b
    ..writeln()
    ..writeln('Ödemenizi en kısa sürede yapmanızı rica ederiz. Ödemeyi '
        'yaptıysanız dekontu bize iletmeniz yeterlidir.')
    ..writeln()
    ..write('İyi çalışmalar');
  final sign = [
    if (i.senderName.isNotEmpty) i.senderName,
    if (i.companyName.isNotEmpty) i.companyName,
  ];
  if (sign.isNotEmpty) b.write(',\n${sign.join('\n')}');
  return b.toString();
}

/// "27 gün gecikti" / "bugün vadesi" (0) biçimi.
String overdueLabel(int days) =>
    days <= 0 ? 'vadesi bugün' : '$days gün gecikti';

/// 01.10.2026
String formatDay(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
