import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// GET /customers/:id/overdue — partnerin vadesi gecmis, odenmemis satis
/// taksitleri. Tanim API'de (customer/overdue.go): odenmemis taksit, vade
/// Istanbul gununden once, siparis taslak/iptal degil. App yeniden hesaplamaz.
class PartnerOverdue {
  const PartnerOverdue(
      {required this.items, required this.totalTry, required this.today});

  /// En eski vade once.
  final List<PartnerOverdueInstallment> items;

  /// Toplam gecikmis tutar (TRY).
  final double totalTry;

  /// API'nin "bugun" dedigi gun (YYYY-MM-DD, Istanbul).
  final String today;

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;

  /// Ayni siparise ait gecikmis taksitler (sablon siparisin tumunu yazar).
  List<PartnerOverdueInstallment> ofOrder(String orderId) => [
        for (final i in items)
          if (i.orderId == orderId) i
      ];

  factory PartnerOverdue.fromJson(Map<String, dynamic> j) => PartnerOverdue(
        items: [
          for (final e in (j['items'] as List?) ?? const [])
            PartnerOverdueInstallment.fromJson(Map<String, dynamic>.from(e))
        ],
        totalTry: parseNum(j['total_try']) ?? 0,
        today: (j['today'] ?? '').toString(),
      );

  static const empty = PartnerOverdue(items: [], totalTry: 0, today: '');
}

class PartnerOverdueInstallment {
  const PartnerOverdueInstallment({
    required this.installmentId,
    required this.orderId,
    required this.code,
    this.contactId,
    this.userId,
    required this.orderDate,
    required this.currency,
    required this.grandTotal,
    required this.orderPaid,
    required this.orderRemaining,
    required this.seq,
    required this.dueDate,
    required this.amount,
    required this.paidAmount,
    required this.remaining,
    required this.remainingTry,
    required this.daysOverdue,
  });

  final String installmentId;
  final String orderId;
  final String code;

  /// Siparisteki yetkili kisi (contacts.id) — "Odeme iste"de one cikar.
  final String? contactId;

  /// Siparisi acan temsilci (users.id).
  final String? userId;
  final DateTime? orderDate;
  final String currency;

  /// Siparis para biriminde.
  final double grandTotal;
  final double orderPaid;
  final double orderRemaining;
  final int seq;
  final DateTime? dueDate;
  final double amount;
  final double paidAmount;
  final double remaining;

  /// Odenmemis kismin TRY karsiligi.
  final double remainingTry;
  final int daysOverdue;

  String get title => code.isEmpty ? l10nCurrent.partnersOrderFallback : code;

  factory PartnerOverdueInstallment.fromJson(Map<String, dynamic> j) {
    String? s(dynamic v) {
      final t = (v ?? '').toString();
      return t.isEmpty ? null : t;
    }

    return PartnerOverdueInstallment(
      installmentId: (j['installment_id'] ?? '').toString(),
      orderId: (j['order_id'] ?? '').toString(),
      code: (j['code'] ?? '').toString(),
      contactId: s(j['contact_id']),
      userId: s(j['user_id']),
      orderDate: DateTime.tryParse((j['order_date'] ?? '').toString()),
      currency: (j['currency'] ?? 'TRY').toString(),
      grandTotal: parseNum(j['grand_total']) ?? 0,
      orderPaid: parseNum(j['order_paid']) ?? 0,
      orderRemaining: parseNum(j['order_remaining']) ?? 0,
      seq: (j['seq'] as num?)?.toInt() ?? 0,
      dueDate: DateTime.tryParse((j['due_date'] ?? '').toString()),
      amount: parseNum(j['amount']) ?? 0,
      paidAmount: parseNum(j['paid_amount']) ?? 0,
      remaining: parseNum(j['remaining']) ?? 0,
      remainingTry: parseNum(j['remaining_try']) ?? 0,
      daysOverdue: (j['days_overdue'] as num?)?.toInt() ?? 0,
    );
  }
}
