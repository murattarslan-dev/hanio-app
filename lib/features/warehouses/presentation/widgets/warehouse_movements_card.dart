import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../stock/stock_module.dart' show stockMoveLabel;

const _icons = {
  'in': Icons.south_west,
  'out': Icons.north_east,
  'transfer': Icons.swap_horiz,
  'adjustment': Icons.tune,
};

/// Hareketin bu depodaki yonu: +giris, -cikis, = sayim.
/// Transferde kaynak depo icin cikis, hedef depo icin giris sayilir.
String movementSign(Map<String, dynamic> m, String warehouseId) {
  switch ('${m['type']}') {
    case 'in':
      return '+';
    case 'out':
      return '-';
    case 'transfer':
      return '${m['to_warehouse_id']}' == warehouseId ? '+' : '-';
  }
  return '=';
}

/// Depo detayinda son stok hareketleri + tumunu gor.
class WarehouseMovementsCard extends StatelessWidget {
  const WarehouseMovementsCard({
    super.key,
    required this.warehouseId,
    required this.movements,
    required this.names,
    required this.onSeeAll,
    this.error,
    this.onRetry,
  });

  final String warehouseId;
  final List<Map<String, dynamic>> movements;
  final Map<String, String> names;
  final VoidCallback onSeeAll;

  /// Hareketler alinamadiysa kisa hata + "Tekrar dene" ("hareket yok" degil).
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioSectionCard(
      label: context.l10n.warehousesRecentMovements,
      action: movements.isEmpty || error != null
          ? null
          : InkWell(
              onTap: onSeeAll,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                // Dokunma hedefi >= 44 dp; Align icerigi ortalar, genislige yayilmaz.
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Align(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(context.l10n.warehousesSeeAll,
                        style: context.type.bodySm.copyWith(
                            fontWeight: FontWeight.w800, color: p.primaryInk))),
              ),
            ),
      child: error != null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Icon(Icons.error_outline, size: 18, color: p.danger),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(error!,
                        style: context.type.bodySm.copyWith(color: p.danger))),
                if (onRetry != null)
                  TextButton(
                      style:
                          TextButton.styleFrom(minimumSize: const Size(44, 44)),
                      onPressed: onRetry,
                      child: Text(context.l10n.commonRetry)),
              ]),
            )
          : movements.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                      child: Text(context.l10n.warehousesNoMovements,
                          style: context.type.bodySm.copyWith(color: p.ink3))),
                )
              : Column(children: [
                  for (var i = 0; i < movements.length; i++)
                    _row(context, movements[i],
                        last: i == movements.length - 1),
                ]),
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m,
      {required bool last}) {
    final p = context.palette;
    final type = '${m['type']}';
    final sign = movementSign(m, warehouseId);
    final (bg, fg) = switch (sign) {
      '+' => (p.primaryTint, p.primaryInk),
      '-' => (p.accentBg, p.accentInk),
      _ => (p.surfaceAlt, p.ink2),
    };
    final when = dayText(m['occurred_at'] ?? m['created_at']);
    final note = (m['note'] ?? '').toString();
    final sub = [stockMoveLabel(m), when, if (note.isNotEmpty) note]
        .where((e) => e.isNotEmpty)
        .join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: last
          ? null
          : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration:
              BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Icon(_icons[type] ?? Icons.inventory_2_outlined,
              size: 16, color: fg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                names['${m['product_id']}'] ??
                    context.l10n.warehousesProductFallback,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
            const SizedBox(height: 2),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption),
          ]),
        ),
        const SizedBox(width: 10),
        Text('$sign${qty(m['quantity'])}',
            style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
      ]),
    );
  }
}
