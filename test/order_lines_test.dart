import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/documents/data/order_lines.dart';

void main() {
  test('once tekli kalemler, sonra paketler; paket ici sort_order sirasinda',
      () {
    final blocks = orderLineBlocks({
      'groups': [
        {'id': 'g1', 'name_snapshot': 'Set', 'quantity': 2},
      ],
      'items': [
        {'name_snapshot': 'c', 'sort_order': 3},
        {
          'name_snapshot': 'b2',
          'sort_order': 2,
          'group_id': 'g1',
          'line_total': 40
        },
        {'name_snapshot': 'a', 'sort_order': 0},
        {
          'name_snapshot': 'b1',
          'sort_order': 1,
          'group_id': 'g1',
          'line_total': 60
        },
        {'name_snapshot': 'd', 'sort_order': 4, 'group_id': 'yok'},
      ],
    });
    // Paketin altinda tekli kalem yok: grubu bulunamayan 'd' de tekli sayilir.
    expect(blocks.map((b) => b.isGroup ? 'G' : b.items.first['name_snapshot']),
        ['a', 'c', 'd', 'G']);
    final g = blocks[3];
    expect(g.items.map((e) => e['name_snapshot']), ['b1', 'b2']);
    expect(g.groupName, 'Set');
    expect(g.groupQty, 2);
    expect(g.groupTotal, 100);
  });

  test('eski siparis: sort_order yoksa gelen sira korunur', () {
    final blocks = orderLineBlocks({
      'items': [
        {'name_snapshot': 'x'},
        {'name_snapshot': 'y'},
      ],
    });
    expect(blocks.map((b) => b.items.first['name_snapshot']), ['x', 'y']);
  });
}
