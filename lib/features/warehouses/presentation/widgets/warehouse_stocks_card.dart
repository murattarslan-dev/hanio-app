import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../products/products_module.dart';
import '../../../stock/stock_module.dart';

/// Stok miktari urunun minimum seviyesinde ya da altindaysa kritik.
bool isLowStock(Map<String, dynamic> s) {
  final min = parseNum(s['min_stock_level']) ?? 0;
  return min > 0 && (parseNum(s['quantity']) ?? 0) <= min;
}

/// Depodaki urunler: ad, stok kodu / kategori / marka, miktar + birim,
/// rezerve/kullanilabilir ve kritik stok uyarisi. Arama ile suzulur.
class WarehouseStocksCard extends StatefulWidget {
  const WarehouseStocksCard(
      {super.key, required this.warehouseId, required this.stocks});
  final String warehouseId;
  final List<Map<String, dynamic>> stocks;

  @override
  State<WarehouseStocksCard> createState() => _WarehouseStocksCardState();
}

class _WarehouseStocksCardState extends State<WarehouseStocksCard> {
  final _q = TextEditingController();
  bool _lowOnly = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  static String _s(Object? v) => (v ?? '').toString();

  bool _matches(Map<String, dynamic> s, String q) {
    if (_lowOnly && !isLowStock(s)) return false;
    if (q.isEmpty) return true;
    return [s['product_name'], s['product_sku'], s['category'], s['brand']]
        .any((v) => _s(v).toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _q.text.trim().toLowerCase();
    final lowCount = widget.stocks.where(isLowStock).length;
    final list = widget.stocks.where((s) => _matches(s, q)).toList();

    return HanioSectionCard(
      label: 'Stoktaki Ürünler · ${widget.stocks.length}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.stocks.length > 5) ...[
          TextField(
            controller: _q,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Ürün, stok kodu, kategori veya marka ara',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: p.surfaceAlt,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (lowCount > 0) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              selected: _lowOnly,
              onSelected: (v) => setState(() => _lowOnly = v),
              avatar:
                  Icon(Icons.warning_amber_rounded, size: 16, color: p.danger),
              label: Text('Kritik stok ($lowCount)'),
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (widget.stocks.isEmpty)
          _empty(p, 'Bu depoda henüz ürün yok. Giriş yaparak stok ekleyin.')
        else if (list.isEmpty)
          _empty(p, 'Aramaya uyan ürün yok')
        else
          for (var i = 0; i < list.length; i++)
            _StockRow(
                warehouseId: widget.warehouseId,
                stock: list[i],
                last: i == list.length - 1),
      ]),
    );
  }

  Widget _empty(AppPalette p, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(t,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: p.ink3)),
      );
}

class _StockRow extends StatelessWidget {
  const _StockRow(
      {required this.warehouseId, required this.stock, required this.last});
  final String warehouseId;
  final Map<String, dynamic> stock;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = stock;
    String str(Object? v) => (v ?? '').toString();
    final name =
        str(s['product_name']).isEmpty ? 'Ürün' : str(s['product_name']);
    final sub = [str(s['product_sku']), str(s['category']), str(s['brand'])]
        .where((e) => e.isNotEmpty)
        .join(' · ');
    final unit = str(s['unit']);
    final quantity = parseNum(s['quantity']) ?? 0;
    // Rezerve: onayli satis siparislerinde bu depodan teslim bekleyen miktar.
    final reserved = parseNum(s['reserved']) ?? 0;
    final available = parseNum(s['available']) ?? quantity - reserved;
    final low = isLowStock(s);
    final pid = str(s['product_id']);
    final tracked =
        str(s['tracking']) == 'lot' || str(s['tracking']) == 'serial';
    final lotCount = (s['lot_count'] as num?)?.toInt() ?? 0;
    final nextExpiry = parseDay(s['next_expiry']);

    return InkWell(
      // Takipli urunde partiler (FEFO), digerlerinde urun detayi.
      onTap: pid.isEmpty
          ? null
          : tracked
              ? () => showLotsSheet(context,
                  warehouseId: warehouseId,
                  productId: pid,
                  productName: name,
                  unit: unit)
              : () => context.goProductDetail(pid),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: last
            ? null
            : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: low ? p.dangerBg : p.primaryTint,
                borderRadius: BorderRadius.circular(11)),
            child: Icon(
                low ? Icons.warning_amber_rounded : Icons.inventory_2_outlined,
                size: 17,
                color: low ? p.danger : p.primaryInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              if (sub.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: p.ink3)),
              ],
              if (low ||
                  reserved != 0 ||
                  lotCount > 0 ||
                  nextExpiry != null) ...[
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (low)
                    HanioChip('Kritik · min ${qty(s['min_stock_level'])}',
                        tone: HanioTone.danger,
                        icon: Icons.warning_amber_rounded),
                  if (reserved != 0)
                    HanioChip('Rezerve ${qty(reserved)}',
                        tone: HanioTone.neutral),
                  if (lotCount > 0)
                    HanioChip('$lotCount parti',
                        tone: HanioTone.neutral, icon: Icons.qr_code_2),
                  if (nextExpiry != null) ExpiryChip(nextExpiry),
                ]),
              ],
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(qty(quantity),
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: quantity < 0 ? p.danger : p.onSurface)),
            Text(reserved != 0 ? 'Kullanılabilir ${qty(available)}' : unit,
                style: TextStyle(fontSize: 11.5, color: p.ink3)),
          ]),
        ]),
      ),
    );
  }
}
