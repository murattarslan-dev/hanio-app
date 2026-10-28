import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../warehouses/warehouses_module.dart';
import '../data/stock_repository.dart';

const _typeLabels = {
  'in': 'Giris',
  'out': 'Cikis',
  'transfer': 'Transfer',
  'adjustment': 'Duzeltme'
};
const _typeIcons = {
  'in': Icons.south_west,
  'out': Icons.north_east,
  'transfer': Icons.swap_horiz,
  'adjustment': Icons.tune,
};

/// Bir hareket türü için palet bazlı çip/metin renkleri.
class _MoveTone {
  const _MoveTone(this.bg, this.ink);
  final Color bg;
  final Color ink;
}

class StockMovementsPage extends StatefulWidget {
  const StockMovementsPage({super.key, this.warehouseId});

  final String? warehouseId;

  @override
  State<StockMovementsPage> createState() => _StockMovementsPageState();
}

class _StockMovementsPageState extends State<StockMovementsPage> {
  final _repo = StockRepository();
  List<Map<String, dynamic>> _items = const [];
  Map<String, String> _products = const {};
  Map<String, String> _warehouses = const {};
  Map<String, String> _users = const {};
  String _filter = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _repo.movements(warehouseId: widget.warehouseId),
        _repo.productNames(),
        _repo.warehouseNames(),
        _repo.userNames(),
      ]);
      if (!mounted) return;
      setState(() {
        _items = results[0] as List<Map<String, dynamic>>;
        _products = results[1] as Map<String, String>;
        _warehouses = results[2] as Map<String, String>;
        _users = results[3] as Map<String, String>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _filtered => _filter.isEmpty
      ? _items
      : _items.where((m) => m['type'] == _filter).toList();

  int _countOf(String key) => key.isEmpty
      ? _items.length
      : _items.where((m) => m['type'] == key).length;

  String _wh(dynamic id) => _warehouses[(id ?? '').toString()] ?? '-';

  String _dt(dynamic v) {
    final s = (v ?? '').toString().replaceFirst('T', ' ');
    return s.length >= 16 ? s.substring(0, 16) : s;
  }

  _MoveTone _tone(String type, AppPalette p) {
    switch (type) {
      case 'in':
        return _MoveTone(p.primaryTint, p.primaryInk);
      case 'out':
        return _MoveTone(p.dangerBg, p.danger);
      case 'adjustment':
        return _MoveTone(p.accentBg, p.accentInk);
      case 'transfer':
      default:
        return _MoveTone(p.surfaceAlt, p.ink2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final title = widget.warehouseId != null
        ? 'Hareketler · ${_warehouses[widget.warehouseId] ?? ''}'
        : 'Depo Hareketleri';

    final body = Column(children: [
      _filters(p),
      Expanded(child: _list(p)),
    ]);

    if (isWide(context)) {
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.line)),
          ),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => widget.warehouseId != null
                  ? context.goWarehouseDetail('${widget.warehouseId}')
                  : context.goWarehouses(),
            ),
            const SizedBox(width: 4),
            Text(title,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
          ]),
        ),
        Expanded(child: body),
      ]);
    }
    return Scaffold(
      body: body,
    );
  }

  Widget _filters(AppPalette p) {
    final entries = [const MapEntry('', 'Tumu'), ..._typeLabels.entries];
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final e = entries[i];
          final selected = _filter == e.key;
          final count = _countOf(e.key);
          return GestureDetector(
            onTap: () => setState(() => _filter = e.key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? p.primary : p.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: selected ? p.primary : p.line2),
                boxShadow: selected ? null : p.shadowSm,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  e.value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : p.ink2,
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.22)
                        : p.surfaceAlt,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : p.ink3,
                    ),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _list(AppPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.error_outline, color: p.danger, size: 30),
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: p.ink2)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Tekrar dene')),
        ]),
      );
    }
    final items = _filtered;
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 40, 16, 116),
          children: [
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.line2),
              ),
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              child: Column(children: [
                Icon(Icons.inbox_outlined, color: p.ink3, size: 34),
                const SizedBox(height: 10),
                Text('Hareket yok',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: p.onSurface)),
                const SizedBox(height: 4),
                Text('Bu filtrede stok hareketi bulunmuyor.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: p.ink3)),
              ]),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
            child: Text('Stok Hareketleri',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
          ),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.line),
              boxShadow: p.shadowSm,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++)
                  _moveRow(p, items[i], last: i == items.length - 1),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _moveRow(AppPalette p, Map<String, dynamic> m, {required bool last}) {
    final type = (m['type'] ?? '').toString();
    final tone = _tone(type, p);
    final product = _products[(m['product_id'] ?? '').toString()] ?? 'Urun';
    final user = _users[(m['user_id'] ?? '').toString()] ?? '';
    final where = type == 'transfer'
        ? '${_wh(m['from_warehouse_id'])} → ${_wh(m['to_warehouse_id'])}'
        : _wh(m['warehouse_id']);
    final note = (m['note'] ?? '').toString();
    final sign = type == 'in' ? '+' : (type == 'out' ? '-' : '');

    final sub = [
      '${_typeLabels[type] ?? type}  ·  $where',
      if (user.isNotEmpty) user,
      if (note.isNotEmpty) note,
    ].where((e) => e.isNotEmpty).join('  ·  ');

    return Container(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tone.bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(_typeIcons[type] ?? Icons.inventory_2_outlined,
                color: tone.ink, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: p.ink3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sign${qty(m['quantity'])}',
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: tone.ink),
              ),
              const SizedBox(height: 2),
              Text(
                _dt(m['created_at']),
                style: TextStyle(fontSize: 11, color: p.ink3),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
