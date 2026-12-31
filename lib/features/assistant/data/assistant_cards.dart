import '../../../core/utils/format.dart';

/// Asistan yanitindaki kartlar. API bunlari arac sonuclarindan uretir (model
/// yazmaz). Bilinmeyen tur ya da kimligi eksik kart yok sayilir.
sealed class AssistantCard {
  const AssistantCard();

  static List<AssistantCard> parseAll(Object? raw) => [
        for (final j in _maps(raw))
          if (_parse(j) case final card?) card,
      ];

  static AssistantCard? _parse(Map<String, dynamic> j) {
    final id = _s(j['id']);
    return switch (j['type']) {
      'payment' when id.isNotEmpty => PaymentCard.fromJson(j),
      'quote' when id.isNotEmpty => QuoteCard.fromJson(j),
      'customer' when id.isNotEmpty => CustomerCard.fromJson(j),
      'choice' => ChoiceCard.fromJson(j),
      'confirm' when id.isNotEmpty => ConfirmCard.fromJson(j),
      'list' => ListCard.fromJson(j),
      _ => null,
    };
  }
}

String _s(Object? v) => v == null ? '' : '$v'.trim();
String? _opt(Object? v) => _s(v).isEmpty ? null : _s(v);
double _n(Object? v) => parseNum(v) ?? 0;
List<Map<String, dynamic>> _maps(Object? v) => [
      for (final e in v is List ? v : const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];

/// Geri alinabilen kayit karti (tahsilat, taslak teklif).
sealed class RecordCard extends AssistantCard {
  const RecordCard(
      {required this.id,
      required this.code,
      required this.status,
      required this.customerName,
      required this.currency,
      required this.canCancel});

  final String id;
  final String code;

  /// Kaydin durumu (cleared | cancelled | draft | confirmed | delivered).
  /// Geri acilan sohbette kayit kalici silinmisse `deleted`.
  final String status;
  final String customerName;
  final String currency;
  final bool canCancel;

  bool get cancelled => status == 'cancelled';
  bool get deleted => status == 'deleted';

  /// Artik gecerli bir kayit degil.
  bool get gone => cancelled || deleted;

  /// Iptal edilmis hali: "Geri al" bir daha gosterilmez.
  RecordCard asCancelled();
}

class PaymentCard extends RecordCard {
  const PaymentCard(
      {required super.id,
      required super.code,
      required super.status,
      required super.customerName,
      required super.currency,
      required super.canCancel,
      required this.amount,
      required this.method,
      required this.accountName,
      required this.date,
      required this.customerBalance});

  factory PaymentCard.fromJson(Map<String, dynamic> j) => PaymentCard(
        id: _s(j['id']),
        code: _s(j['code']),
        status: _s(j['status']),
        customerName: _s(j['customer_name']),
        currency: _opt(j['currency']) ?? 'TRY',
        canCancel: j['can_cancel'] == true,
        amount: _n(j['amount']),
        method: _s(j['method']),
        accountName: _s(j['account_name']),
        date: _s(j['date']),
        customerBalance: parseNum(j['customer_balance']),
      );

  final double amount;
  final String method;
  final String accountName;
  final String date;

  /// Kayittan sonraki cari bakiye; bilinmiyorsa null.
  final double? customerBalance;

  /// ODM- kodu para cikisidir (tahsilat THS-).
  bool get isOut => code.toUpperCase().startsWith('ODM');

  // Bakiye iptalle degisir ve yenisi yanitta gelmez: eski tutar gosterilmez.
  @override
  PaymentCard asCancelled() => PaymentCard(
      id: id,
      code: code,
      status: 'cancelled',
      customerName: customerName,
      currency: currency,
      canCancel: false,
      amount: amount,
      method: method,
      accountName: accountName,
      date: date,
      customerBalance: null);
}

typedef QuoteLine = ({
  String name,
  double quantity,
  double unitPrice,
  double total
});
typedef QuoteInstallment = ({String dueDate, double amount});

class QuoteCard extends RecordCard {
  const QuoteCard(
      {required super.id,
      required super.code,
      required super.status,
      required super.customerName,
      required super.currency,
      required super.canCancel,
      required this.subtotal,
      required this.taxTotal,
      required this.grandTotal,
      required this.items,
      required this.installments});

  factory QuoteCard.fromJson(Map<String, dynamic> j) => QuoteCard(
        id: _s(j['id']),
        code: _s(j['code']),
        status: _s(j['status']),
        customerName: _s(j['customer_name']),
        currency: _opt(j['currency']) ?? 'TRY',
        canCancel: j['can_cancel'] == true,
        subtotal: _n(j['subtotal']),
        taxTotal: _n(j['tax_total']),
        grandTotal: _n(j['grand_total']),
        items: [
          for (final i in _maps(j['items']))
            (
              name: _s(i['name']),
              quantity: _n(i['quantity']),
              unitPrice: _n(i['unit_price']),
              total: _n(i['total'])
            ),
        ],
        installments: [
          for (final i in _maps(j['installments']))
            (dueDate: _s(i['due_date']), amount: _n(i['amount'])),
        ],
      );

  final double subtotal;
  final double taxTotal;
  final double grandTotal;
  final List<QuoteLine> items;
  final List<QuoteInstallment> installments;

  /// Musteriye gonderilmemis taslak.
  bool get isDraft => status == 'draft' || status.isEmpty;

  /// Taksitler esitse "3 × 4.400,00" tek satirda gosterilir.
  bool get equalInstallments => installments
      .every((i) => (i.amount - installments.first.amount).abs() < 0.005);

  @override
  QuoteCard asCancelled() => QuoteCard(
      id: id,
      code: code,
      status: 'cancelled',
      customerName: customerName,
      currency: currency,
      canCancel: false,
      subtotal: subtotal,
      taxTotal: taxTotal,
      grandTotal: grandTotal,
      items: items,
      installments: installments);
}

typedef ChoiceOption = ({
  String id,
  String label,
  String? detail,
  String? badge
});

class ChoiceCard extends AssistantCard {
  const ChoiceCard(
      {required this.kind, required this.title, required this.options});

  factory ChoiceCard.fromJson(Map<String, dynamic> j) => ChoiceCard(
        kind: _s(j['kind']),
        title: _s(j['title']),
        options: [
          for (final o in _maps(j['options']))
            if (_s(o['id']).isNotEmpty && _s(o['label']).isNotEmpty)
              (
                id: _s(o['id']),
                label: _s(o['label']),
                detail: _opt(o['detail']),
                badge: _opt(o['badge'])
              ),
        ],
      );

  /// customer | product | account; secimde `selection.type` olarak geri gider.
  final String kind;
  final String title;
  final List<ChoiceOption> options;
}

enum ConfirmStatus { pending, done, cancelled, superseded, expired }

ConfirmStatus confirmStatusOf(Object? v) =>
    // Taninmayan durum: dugmeler calismaz.
    ConfirmStatus.values.asNameMap()[v] ?? ConfirmStatus.expired;

/// Kayittan once gosterilen islem ozeti; onaylaninca API bu ozeti isler.
class ConfirmCard extends AssistantCard {
  const ConfirmCard(
      {required this.id,
      required this.status,
      required this.cancelling,
      required this.intro,
      required this.contactName,
      required this.note,
      required this.record,
      required this.effects});

  /// Kaydi okunamayan ozet cizilmez (yanit metni zaten ozeti tasir).
  static ConfirmCard? fromJson(Map<String, dynamic> j) {
    final r = j['record'];
    if (r is! Map) return null;
    final m = Map<String, dynamic>.from(r);
    final action = _s(j['action']);
    final record = switch (action) {
      'payment' || 'payment_cancel' => PaymentCard.fromJson(m),
      'quote' || 'quote_cancel' => QuoteCard.fromJson(m),
      _ => null,
    };
    if (record == null) return null;
    return ConfirmCard(
        id: _s(j['id']),
        status: confirmStatusOf(j['status']),
        cancelling: action.endsWith('_cancel'),
        intro: _s(j['intro']),
        contactName: _s(j['contact_name']),
        note: _s(j['note']),
        record: record,
        effects: [
          for (final e in j['effects'] is List ? j['effects'] as List : [])
            _s(e),
        ]);
  }

  final String id;
  final ConfirmStatus status;

  /// Var olan bir kaydin iptali.
  final bool cancelling;

  /// Ozeti kart gosterdigi icin yanit metninin yerine yazilan kisa giris.
  final String intro;

  /// Kullanicinin andigi yetkili kisi (kayit firmasina yapilir).
  final String contactName;
  final String note;

  /// Yeni kayitta kodu bos, kimligi anlamsizdir: acilmaz.
  final RecordCard record;
  final List<String> effects;

  ConfirmCard withStatus(ConfirmStatus s) => ConfirmCard(
      id: id,
      status: s,
      cancelling: cancelling,
      intro: intro,
      contactName: contactName,
      note: note,
      record: record,
      effects: effects);
}

class CustomerCard extends AssistantCard {
  const CustomerCard(
      {required this.id,
      required this.name,
      required this.balance,
      required this.currency,
      required this.overdueAmount});

  factory CustomerCard.fromJson(Map<String, dynamic> j) => CustomerCard(
        id: _s(j['id']),
        name: _s(j['name']),
        balance: _n(j['balance']),
        currency: _opt(j['currency']) ?? 'TRY',
        overdueAmount: _n(j['overdue_amount']),
      );

  final String id;
  final String name;
  final double balance;
  final String currency;
  final double overdueAmount;
}

typedef CardTarget = ({String type, String id});
typedef CardRow = ({
  String title,
  String? detail,
  String? value,
  CardTarget? target
});

class ListCard extends AssistantCard {
  const ListCard({required this.title, required this.rows, required this.more});

  factory ListCard.fromJson(Map<String, dynamic> j) => ListCard(
        title: _s(j['title']),
        more: j['more'] == true,
        rows: [
          for (final r in _maps(j['rows']))
            (
              title: _s(r['title']),
              detail: _opt(r['detail']),
              value: _opt(r['value']),
              target: _target(r['target'])
            ),
        ],
      );

  static CardTarget? _target(Object? v) {
    if (v is! Map) return null;
    final type = _s(v['type']), id = _s(v['id']);
    return type.isEmpty || id.isEmpty ? null : (type: type, id: id);
  }

  final String title;
  final List<CardRow> rows;
  final bool more;
}
