import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../data/stock_repository.dart';

const _typeLabels = {'in': 'Giris', 'out': 'Cikis', 'transfer': 'Transfer', 'adjustment': 'Duzeltme'};
const _typeColors = {
  'in': Color(0xFF059669),
  'out': Color(0xFFDC2626),
  'transfer': Color(0xFF2563EB),
  'adjustment': Color(0xFFD97706),
};
const _typeIcons = {
  'in': Icons.south_west,
  'out': Icons.north_east,
  'transfer': Icons.swap_horiz,
  'adjustment': Icons.tune,
};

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

  List<Map<String, dynamic>> get _filtered =>
      _filter.isEmpty ? _items : _items.where((m) => m['type'] == _filter).toList();

  String _wh(dynamic id) => _warehouses[(id ?? '').toString()] ?? '-';

  String _dt(dynamic v) {
    final s = (v ?? '').toString().replaceFirst('T', ' ');
    return s.length >= 16 ? s.substring(0, 16) : s;
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.warehouseId != null
        ? 'Hareketler · ${_warehouses[widget.warehouseId] ?? ''}'
        : 'Depo Hareketleri';
    final back = widget.warehouseId != null ? '/m/warehouses/${widget.warehouseId}' : '/m/warehouses';

    final body = Column(children: [
      _filters(),
      Expanded(child: _list()),
    ]);

    if (isWide(context)) {
      final scheme = Theme.of(context).colorScheme;
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(children: [
            IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go(back)),
            const SizedBox(width: 4),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ]),
        ),
        Expanded(child: body),
      ]);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go(back)),
      ),
      body: body,
    );
  }

  Widget _filters() {
    final entries = [const MapEntry('', 'Tumu'), ..._typeLabels.entries];
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final e = entries[i];
          return ChoiceChip(
            label: Text(e.value),
            selected: _filter == e.key,
            onSelected: (_) => setState(() => _filter = e.key),
          );
        },
      ),
    );
  }

  Widget _list() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Tekrar dene')),
        ]),
      );
    }
    final items = _filtered;
    if (items.isEmpty) {
      return Center(
          child: Text('Hareket yok', style: TextStyle(color: Theme.of(context).colorScheme.outline)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        itemCount: items.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final m = items[i];
          final type = (m['type'] ?? '').toString();
          final color = _typeColors[type] ?? Theme.of(context).colorScheme.outline;
          final product = _products[(m['product_id'] ?? '').toString()] ?? 'Urun';
          final user = _users[(m['user_id'] ?? '').toString()] ?? '';
          final where = type == 'transfer'
              ? '${_wh(m['from_warehouse_id'])} → ${_wh(m['to_warehouse_id'])}'
              : _wh(m['warehouse_id']);
          final sign = type == 'in' ? '+' : (type == 'out' ? '-' : '');
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(_typeIcons[type] ?? Icons.inventory_2_outlined, color: color, size: 20),
            ),
            title: Text(product),
            subtitle: Text([
              '${_typeLabels[type] ?? type}  ·  $where',
              _dt(m['created_at']),
              if (user.isNotEmpty) user,
              if ((m['note'] ?? '').toString().isNotEmpty) m['note'],
            ].where((e) => (e ?? '').toString().isNotEmpty).join('\n')),
            isThreeLine: true,
            trailing: Text('$sign${qty(m['quantity'])}',
                style: TextStyle(fontWeight: FontWeight.w700, color: color)),
          );
        },
      ),
    );
  }
}
