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

  /// Paketin KDV hariç toplamı (bileşen satır toplamları).
  double get groupTotal =>
      items.fold(0.0, (s, it) => s + _d(it['line_total'], 0));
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
