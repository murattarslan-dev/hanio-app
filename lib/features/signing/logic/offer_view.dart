import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';
import '../../documents/documents_module.dart';
import 'signing_status.dart';

/// Musterinin imza sayfasindaki teklif detayi: satirlar (iskonto, KDV, paket
/// icerikleri) ve odeme plani. Saf fonksiyonlar; dondurulmus belgenin
/// `order` alanindan uretilir. test/features/signing/offer_view_test.dart.

double _d(Object? v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
String _s(Object? v) => (v ?? '').toString().trim();

/// Teklifteki tek bir satir (urun ya da paket).
class OfferLine {
  const OfferLine({
    required this.name,
    required this.detail,
    required this.total,
    this.discount = '',
    this.tax = '',
    this.components = const [],
  });

  final String name;
  final String detail; // "4 × 4.200,00 TRY"
  final String total; // KDV haric satir tutari
  final String discount; // "İskonto −1.200,00 TRY (3 adet)" ya da ''
  final String tax; // "KDV %20" ya da ''
  final List<String> components; // paket icerigi: "İmplant Seti × 4"
}

String _taxText(Iterable<Map<String, dynamic>> items) {
  final rates = <String>{for (final it in items) qty(_d(it['tax_rate']))};
  if (rates.isEmpty) return '';
  return l10nCurrent.signingOfferTax(rates.join(' / %'));
}

List<OfferLine> offerLines(Map<String, dynamic> order) {
  final cur = _s(order['currency']).isEmpty ? 'TRY' : _s(order['currency']);
  final out = <OfferLine>[];
  for (final b in orderLineBlocks(order)) {
    if (b.isGroup) {
      final price = _d(b.group?['package_price']);
      out.add(OfferLine(
        name: l10nCurrent.signingOfferPackageName(b.groupName),
        detail: l10nCurrent.signingOfferPackageDetail(
            qty(b.groupQty), money(price, currency: cur)),
        total: money(b.groupTotal, currency: cur),
        tax: _taxText(b.items),
        components: [
          for (final it in b.items)
            '${_s(it['name_snapshot']).isEmpty ? _s(it['category']) : _s(it['name_snapshot'])} × ${qty(_d(it['quantity']))}',
        ],
      ));
      continue;
    }
    for (final it in b.items) {
      final disc = _d(it['discount']);
      final dq = it['discount_qty'];
      out.add(OfferLine(
        name: _s(it['name_snapshot']).isEmpty
            ? _s(it['category'])
            : _s(it['name_snapshot']),
        detail:
            '${qty(_d(it['quantity']))} × ${money(it['unit_price'], currency: cur)}',
        total: money(it['line_total'], currency: cur),
        discount: disc > 0
            ? (dq == null
                ? l10nCurrent.signingOfferDiscount(money(disc, currency: cur))
                : l10nCurrent.signingOfferDiscountQty(
                    money(disc, currency: cur), qty(_d(dq))))
            : '',
        tax: _taxText([it]),
      ));
    }
  }
  return out;
}

/// Teklifteki toplam iskonto (satir iskontolarinin toplami).
double offerDiscountTotal(Map<String, dynamic> order) {
  var sum = 0.0;
  for (final it in (order['items'] as List?) ?? const []) {
    if (it is Map) sum += _d(it['discount']);
  }
  return sum;
}

/// Odeme planinin bir satiri.
class PaymentRow {
  const PaymentRow(this.label, this.due, this.amount);
  final String label; // "1. taksit" / "Tek ödeme"
  final String due; // "15.11.2026"
  final String amount; // "15.840,00 TRY"
}

List<PaymentRow> paymentRows(Map<String, dynamic> order) {
  final cur = _s(order['currency']).isEmpty ? 'TRY' : _s(order['currency']);
  final insts = [
    for (final e in (order['installments'] as List?) ?? const [])
      if (e is Map) Map<String, dynamic>.from(e),
  ]..sort((a, b) => _d(a['seq']).compareTo(_d(b['seq'])));
  return [
    for (var i = 0; i < insts.length; i++)
      PaymentRow(
        insts.length == 1
            ? l10nCurrent.signingOfferSinglePayment
            : l10nCurrent.signingOfferInstallment(i + 1),
        trDateTime(insts[i]['due_date']).split(' ').first,
        money(insts[i]['amount'], currency: cur),
      ),
  ];
}

/// Taraf (firma/musteri) icin gosterilecek satirlar; bos olanlar atlanir.
List<String> partyLines(Map<String, dynamic> p,
    {Map<String, dynamic>? contact}) {
  final legal = _s(p['legal_name']).isNotEmpty
      ? _s(p['legal_name'])
      : _s(p['company_name']);
  final tax = [_s(p['tax_office']), _s(p['tax_number'])]
      .where((e) => e.isNotEmpty)
      .join(' ');
  final addr = [_s(p['address']), _s(p['district']), _s(p['city'])]
      .where((e) => e.isNotEmpty)
      .join(', ');
  final c = contact ?? const {};
  final who =
      [_s(c['name']), _s(c['title'])].where((e) => e.isNotEmpty).join(', ');
  return [
    if (legal.isNotEmpty && legal != _s(p['name'])) legal,
    if (tax.isNotEmpty) l10nCurrent.signingPartyTax(tax),
    if (addr.isNotEmpty) addr,
    if (_s(p['phone']).isNotEmpty)
      l10nCurrent.signingPartyPhone(_s(p['phone'])),
    if (_s(p['email']).isNotEmpty) _s(p['email']),
    if (who.isNotEmpty) l10nCurrent.signingPartyContact(who),
  ];
}
