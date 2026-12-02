import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/stock_repository.dart';
import '../logic/stock_lots.dart';
import '../../../l10n/l10n.dart';

/// Sayfa basina hareket (sunucuda sayfalanir: GET /stock-movements?page=).
const _pageSize = 50;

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
  int _total = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [silent]: veri varken (asagi cekip yenileme) listeyi spinner'a cevirmez.
  Future<void> _load({bool silent = false, int? page}) async {
    final pg = page ?? _page;
    if (!silent || _items.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        _repo.movementsPage(
            warehouseId: widget.warehouseId,
            type: _filter,
            page: pg,
            limit: _pageSize),
        if (_warehouses.isEmpty) _repo.warehouseNames(),
        if (_users.isEmpty) _repo.userNames(),
      ]);
      final res = results[0] as ({List<Map<String, dynamic>> items, int total});
      var i = 1;
      final warehouses = _warehouses.isEmpty
          ? results[i++] as Map<String, String>
          : _warehouses;
      final users =
          _users.isEmpty ? results[i++] as Map<String, String> : _users;
      // Urun adi yanitta (product_name) gelir; eski API icin eksikleri oku.
      final missing = {
        for (final m in res.items)
          if ((m['product_name'] ?? '').toString().isEmpty &&
              !_products.containsKey((m['product_id'] ?? '').toString()))
            (m['product_id'] ?? '').toString(),
      };
      final products = missing.isEmpty
          ? _products
          : {..._products, ...await _repo.productNames(need: missing)};
      if (!mounted) return;
      setState(() {
        _items = res.items;
        _total = res.total;
        _products = products;
        _warehouses = warehouses;
        _users = users;
        _loading = false;
        _error = null;
        _page = pg;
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

  void _setFilter(String v) {
    setState(() => _filter = v);
    _load(page: 1);
  }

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
          ? context.l10n.stockMovementsTitle(whName)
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
          HanioFilter('', context.l10n.stockFilterAll),
          for (final e in stockMoveTypeLabels.entries)
            HanioFilter(e.key, e.value),
        ],
        selected: _filter,
        onSelect: _setFilter,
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
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 116),
          children: [
            if (_filter.isNotEmpty)
              HanioNoResults(
                  title: context.l10n.stockMovementsNoResultsTitle,
                  subtitle: context.l10n.stockMovementsNoResultsSubtitle,
                  onClear: () => _setFilter(''))
            else
              HanioEmptyState(
                icon: Icons.inbox_outlined,
                title: context.l10n.stockMovementsEmptyTitle,
                subtitle: context.l10n.stockMovementsEmptySubtitle,
              ),
          ],
        ),
      );
    }
    final items = _items;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 116),
        children: [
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
            page: _page,
            pageSize: _pageSize,
            total: _total,
            noun: context.l10n.stockMovementsPagerNoun,
            onPage: (v) => _load(page: v, silent: true),
          ),
        ],
      ),
    );
  }

  Widget _moveRow(AppPalette p, Map<String, dynamic> m, {required bool last}) {
    final type = (m['type'] ?? '').toString();
    final tone = _tone(type, p);
    final pn = (m['product_name'] ?? '').toString();
    final product = pn.isNotEmpty
        ? pn
        : _products[(m['product_id'] ?? '').toString()] ??
            context.l10n.stockProductFallback;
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
                  style: context.type.bodySm.copyWith(
                      fontWeight: FontWeight.w800, color: p.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption,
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
                style: context.type.body
                    .copyWith(fontWeight: FontWeight.w800, color: tone.ink),
              ),
              const SizedBox(height: 2),
              Text(
                _dt(m['occurred_at'] ?? m['created_at']),
                style: context.type.micro.copyWith(fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
