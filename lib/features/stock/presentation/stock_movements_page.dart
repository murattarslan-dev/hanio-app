import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/stock_repository.dart';
import '../logic/stock_lots.dart';

/// Ekranda bir sayfada gosterilen hareket sayisi (API en fazla 200 son
/// hareketi dondurur; sayfalama istemcide yapilir).
const _pageSize = 50;
const _apiLimit = 200;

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
  int _page = 1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [silent]: veri varken (asagi cekip yenileme) listeyi spinner'a cevirmez.
  Future<void> _load({bool silent = false}) async {
    if (!silent || _items.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        _repo.movements(warehouseId: widget.warehouseId),
        _repo.warehouseNames(),
        _repo.userNames(),
      ]);
      final items = results[0] as List<Map<String, dynamic>>;
      final products = await _repo.productNames(need: {
        for (final m in items) (m['product_id'] ?? '').toString(),
      });
      if (!mounted) return;
      setState(() {
        _items = items;
        _products = products;
        _warehouses = results[1] as Map<String, String>;
        _users = results[2] as Map<String, String>;
        _loading = false;
        _error = null;
        _page = 1;
      });
    } catch (e) {
      if (!mounted) return;
      if (silent && _items.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
        return;
      }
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

  String _dt(dynamic v) => dateTimeText(v);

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
    final whName = _warehouses[widget.warehouseId];
    return ShellTitle(
      title: widget.warehouseId != null && whName != null
          ? 'Hareketler · $whName'
          : null,
      child: Scaffold(
        body: Column(children: [
          _filters(p),
          Expanded(child: _list(p)),
        ]),
      ),
    );
  }

  Widget _filters(AppPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: HanioFilterChips(
        filters: [
          HanioFilter('', 'Tümü', count: _countOf('')),
          for (final e in stockMoveTypeLabels.entries)
            HanioFilter(e.key, e.value, count: _countOf(e.key)),
        ],
        selected: _filter,
        onSelect: (v) => setState(() {
          _filter = v;
          _page = 1;
        }),
      ),
    );
  }

  Widget _list(AppPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 60, 16, 116),
          children: [HanioError(message: _error, onRetry: _load)],
        ),
      );
    }
    final all = _filtered;
    if (all.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 116),
          children: [
            if (_filter.isNotEmpty)
              HanioNoResults(
                  title: 'Hareket yok',
                  subtitle: 'Bu türde stok hareketi bulunmuyor.',
                  onClear: () => setState(() {
                        _filter = '';
                        _page = 1;
                      }))
            else
              const HanioEmptyState(
                icon: Icons.inbox_outlined,
                title: 'Henüz stok hareketi yok',
                subtitle:
                    'Stok girişi, çıkış, transfer ve sayımlar burada listelenir.',
              ),
          ],
        ),
      );
    }
    final pages = (all.length + _pageSize - 1) ~/ _pageSize;
    final page = _page.clamp(1, pages);
    final items = all.skip((page - 1) * _pageSize).take(_pageSize).toList();
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 116),
        children: [
          if (_items.length >= _apiLimit)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
              child: Text('Son $_apiLimit hareket gösteriliyor.',
                  style: TextStyle(fontSize: 12, color: p.ink3)),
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
          HanioPager(
            page: page,
            pageSize: _pageSize,
            total: all.length,
            noun: 'hareket',
            onPage: (v) => setState(() => _page = v),
          ),
        ],
      ),
    );
  }

  Widget _moveRow(AppPalette p, Map<String, dynamic> m, {required bool last}) {
    final type = (m['type'] ?? '').toString();
    final tone = _tone(type, p);
    final product = _products[(m['product_id'] ?? '').toString()] ?? 'Ürün';
    final user = _users[(m['user_id'] ?? '').toString()] ?? '';
    final where = type == 'transfer'
        ? '${_wh(m['from_warehouse_id'])} → ${_wh(m['to_warehouse_id'])}'
        : _wh(m['warehouse_id']);
    final note = (m['note'] ?? '').toString();
    final sign = type == 'in' ? '+' : (type == 'out' ? '-' : '');

    final sub = [
      '${stockMoveLabel(m)}  ·  $where',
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
                _dt(m['occurred_at'] ?? m['created_at']),
                style: TextStyle(fontSize: 11, color: p.ink3),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
