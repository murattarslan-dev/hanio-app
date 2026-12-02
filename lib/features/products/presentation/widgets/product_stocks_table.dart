import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../warehouses/warehouses_module.dart';
import '../../../../l10n/l10n.dart';

/// Urunun hangi depoda ne kadar oldugu: Depo | Miktar | Rezerve | Kullanılabilir
/// + toplam satiri. Depo adina dokununca depo detayina gider.
class ProductStocksTable extends StatelessWidget {
  const ProductStocksTable(
      {super.key,
      required this.stocks,
      this.unit = '',
      this.minLevel = 0,
      this.error,
      this.onRetry});

  final List<Map<String, dynamic>> stocks;

  /// Stoklar alinamadiysa hata metni; "hicbir depoda yok" yerine gosterilir.
  final String? error;
  final VoidCallback? onRetry;
  final String unit;

  /// Urun min. stok seviyesi; depo miktari bunun altindaysa uyari ikonu.
  final double minLevel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(Icons.error_outline, size: 18, color: p.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(context.l10n.productsStocksLoadFailed(error!),
                style: context.type.bodySm),
          ),
          if (onRetry != null)
            TextButton(
                onPressed: onRetry, child: Text(context.l10n.commonRetry)),
        ]),
      );
    }
    if (stocks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(context.l10n.productsStocksEmpty,
            style: context.type.bodySm.copyWith(color: p.ink3)),
      );
    }

    double sum(String k) => stocks.fold(0, (s, e) => s + (parseNum(e[k]) ?? 0));
    final hasReserved =
        stocks.any((e) => (parseNum(e['reserved_quantity']) ?? 0) != 0);
    final head = context.type.caption
        .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.3);
    final cell = context.type.bodySm
        .copyWith(fontWeight: FontWeight.w700, color: p.onSurface);
    final total = context.type.bodySm
        .copyWith(fontWeight: FontWeight.w800, color: p.onSurface);

    Widget num(String text, TextStyle st) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(text, textAlign: TextAlign.right, style: st));

    TableRow row(Map<String, dynamic> s) {
      final q = parseNum(s['quantity']) ?? 0;
      final low = minLevel > 0 && q <= minLevel;
      final wid = (s['warehouse_id'] ?? '').toString();
      return TableRow(
        decoration:
            BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
        children: [
          InkWell(
            onTap: wid.isEmpty ? null : () => context.goWarehouseDetail(wid),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                if (low) ...[
                  Tooltip(
                    message: context.l10n.productsStocksBelowMin,
                    child: Icon(Icons.warning_amber_rounded,
                        size: 15, color: p.danger),
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                      (s['warehouse_name'] ??
                              context.l10n.productsStocksWarehouseFallback)
                          .toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySm.copyWith(
                          fontWeight: FontWeight.w700, color: p.primaryInk)),
                ),
              ]),
            ),
          ),
          num(qty(q), cell.copyWith(color: q < 0 ? p.danger : null)),
          if (hasReserved)
            num(qty(s['reserved_quantity']), cell.copyWith(color: p.ink2)),
          if (hasReserved) num(qty(s['available_quantity']), cell),
        ],
      );
    }

    return Table(
      columnWidths: {
        0: const FlexColumnWidth(2.2),
        1: const FlexColumnWidth(1),
        if (hasReserved) 2: const FlexColumnWidth(1),
        if (hasReserved) 3: const FlexColumnWidth(1.3),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration:
              BoxDecoration(border: Border(bottom: BorderSide(color: p.line2))),
          children: [
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child:
                    Text(context.l10n.productsStocksColWarehouse, style: head)),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  unit.isEmpty
                      ? context.l10n.productsStocksColQty
                      : context.l10n
                          .productsStocksColQtyUnit(unit.toUpperCase()),
                  textAlign: TextAlign.right,
                  style: head),
            ),
            if (hasReserved)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(context.l10n.productsStocksColReserved,
                      textAlign: TextAlign.right, style: head)),
            if (hasReserved)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(context.l10n.productsStocksColAvailable,
                      textAlign: TextAlign.right, style: head)),
          ],
        ),
        for (final s in stocks) row(s),
        TableRow(children: [
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(context.l10n.productsStocksTotal, style: total)),
          num(qty(sum('quantity')), total),
          if (hasReserved)
            num(qty(sum('reserved_quantity')), total.copyWith(color: p.ink2)),
          if (hasReserved) num(qty(sum('available_quantity')), total),
        ]),
      ],
    );
  }
}
