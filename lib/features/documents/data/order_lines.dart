import '../../../l10n/l10n.dart';

/// Sipariş kalemlerini gösterim sırasına dizer: önce tekli kalemler, ardından
/// paketler (paket bileşenleri items[].group_id ile kendi başlığı altında).
/// Paketin altına tekli kalem gelmez. Her grup kendi içinde sort_order
/// sırasını korur. Detay ekranı ve PDF aynı sırayı kullanır (bkz. API
/// order_summary.go — sunucu özeti de aynı mantıkta).
class OrderLineBlock {
  const OrderLineBlock(this.items, {this.group});

  /// Paket kaydı (orders.groups[]); normal kalemde null.
  final Map<String, dynamic>? group;
  final List<Map<String, dynamic>> items;

  bool get isGroup => group != null;
  String get groupName =>
      (group?['name_snapshot'] ?? l10nCurrent.documentsPackageFallback)
          .toString();
  double get groupQty => _d(group?['quantity'], 1);

  /// Paketin KDV hariç toplamı (bileşen satır tutarları, genel iskonto öncesi).
  double get groupTotal => items.fold(0.0, (s, it) => s + lineAmount(it));
}

/// Kalemin genel (fatura altı) iskonto ÖNCESİ tutarı, KDV hariç. API'de
/// line_total genel iskonto payı (general_discount) düşülmüş net tutardır;
/// belgeler satırı iskonto öncesi gösterir, genel iskonto toplamlarda ayrı
/// satırdır (bkz. API order/custom_total_logic.go).
double lineAmount(Map it) =>
    _d(it['line_total'], 0) + _d(it['general_discount'], 0);

/// Siparişin genel (fatura altı) iskontosu, KDV hariç (yoksa 0).
double orderGeneralDiscount(Map order) => _d(order['discount_total'], 0);

/// Genel iskonto satirinin turu: pozitif fark iskonto (toplamdan duser,
/// "Genel iskonto"), negatif fark alista fatura farki (toplama eklenir,
/// "Fatura farkı"; API discount_total < 0, bkz. order/custom_total_logic.go).
enum GeneralDiffKind { none, discount, surcharge }

GeneralDiffKind generalDiffKind(double discount) => discount > 0.00005
    ? GeneralDiffKind.discount
    : (discount < -0.00005 ? GeneralDiffKind.surcharge : GeneralDiffKind.none);

/// Toplam satırları: genel iskonto varsa "Ara toplam" iskonto öncesidir,
/// ardından "Genel iskonto" (alışta negatifse "Fatura farkı") ve "KDV matrahı"
/// (= subtotal) gelir.
({double gross, double discount, double net}) orderSubtotals(Map order) {
  final net = _d(order['subtotal'], 0);
  final disc = orderGeneralDiscount(order);
  return (gross: net + disc, discount: disc, net: net);
}

List<OrderLineBlock> orderLineBlocks(Map<String, dynamic> order) {
  final raw = [
    for (final e in (order['items'] as List?) ?? const [])
      if (e is Map) Map<String, dynamic>.from(e),
  ];
  // Stabil sıralama: sort_order eşitse (eski siparişler) gelen sıra korunur.
  final indexed = raw.asMap().entries.toList()
    ..sort((a, b) {
      final c =
          _d(a.value['sort_order'], 0).compareTo(_d(b.value['sort_order'], 0));
      return c != 0 ? c : a.key.compareTo(b.key);
    });

  final groups = <String, Map<String, dynamic>>{
    for (final g in (order['groups'] as List?) ?? const [])
      if (g is Map) '${g['id']}': Map<String, dynamic>.from(g),
  };

  final singles = <OrderLineBlock>[];
  final packs = <OrderLineBlock>[];
  final byGroup = <String, OrderLineBlock>{};
  for (final e in indexed) {
    final it = e.value;
    final gid = (it['group_id'] ?? '').toString();
    final g = gid.isEmpty ? null : groups[gid];
    if (g == null) {
      singles.add(OrderLineBlock([it]));
      continue;
    }
    final block = byGroup.putIfAbsent(gid, () {
      final b = OrderLineBlock([], group: g);
      packs.add(b);
      return b;
    });
    block.items.add(it);
  }
  return [...singles, ...packs];
}

double _d(dynamic v, double def) =>
    v is num ? v.toDouble() : (double.tryParse('$v') ?? def);
