import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';

const _labels = {
  'in': 'Giriş',
  'out': 'Çıkış',
  'transfer': 'Transfer',
  'adjustment': 'Sayım'
};
const _icons = {
  'in': Icons.south_west,
  'out': Icons.north_east,
  'transfer': Icons.swap_horiz,
  'adjustment': Icons.tune,
};
const _months = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara'
];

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
  });

  final String warehouseId;
  final List<Map<String, dynamic>> movements;
  final Map<String, String> names;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioSectionCard(
      label: 'Son Hareketler',
      action: movements.isEmpty
          ? null
          : InkWell(
              onTap: onSeeAll,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text('Tümü',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.primaryInk)),
              ),
            ),
      child: movements.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                  child: Text('Henüz hareket yok',
                      style: TextStyle(fontSize: 13.5, color: p.ink3))),
            )
          : Column(children: [
              for (var i = 0; i < movements.length; i++)
                _row(context, movements[i], last: i == movements.length - 1),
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
    final at =
        DateTime.tryParse('${m['occurred_at'] ?? m['created_at']}')?.toLocal();
    final when =
        at == null ? '' : '${at.day} ${_months[at.month - 1]} ${at.year}';
    final note = (m['note'] ?? '').toString();
    final sub = [_labels[type] ?? type, when, if (note.isNotEmpty) note]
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
            Text(names['${m['product_id']}'] ?? 'Ürün',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
            const SizedBox(height: 2),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: p.ink3)),
          ]),
        ),
        const SizedBox(width: 10),
        Text('$sign${qty(m['quantity'])}',
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
    );
  }
}
