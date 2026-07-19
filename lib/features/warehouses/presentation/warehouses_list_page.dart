import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_list_cubit.dart';

const warehouseTypeLabels = {'main': 'Merkez', 'vehicle': 'Araç', 'store': 'Mağaza'};

const _typeColors = {
  'main': Color(0xFF0F6E56),
  'vehicle': Color(0xFF2563EB),
  'store': Color(0xFFD97706),
};

IconData warehouseIcon(String type) => switch (type) {
      'vehicle' => Icons.local_shipping_outlined,
      'store' => Icons.storefront_outlined,
      _ => Icons.warehouse_outlined,
    };

class WarehousesListPage extends StatelessWidget {
  const WarehousesListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WarehouseListCubit(WarehouseRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cfg = moduleByKey('warehouses')!;
  final repo = WarehouseRepository();
  await openCrudForm(context, config: cfg, onSave: (b) async {
    try {
      await repo.create(b);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  });
  if (context.mounted) context.read<WarehouseListCubit>().load();
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();
  static const _filters = [('', 'Tümü'), ('main', 'Merkez'), ('vehicle', 'Araç'), ('store', 'Mağaza')];
  @override
  Widget build(BuildContext context) {
    final current = context.select((WarehouseListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (final f in _filters) Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(label: Text(f.$2), selected: current == f.$1, onSelected: (_) => context.read<WarehouseListCubit>().setFilter(f.$1)),
        ),
      ]),
    );
  }
}

// DESKTOP
class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(children: [
          Text('Depolar', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<WarehouseListCubit, WarehouseListState>(builder: (_, s) => Text('· ${s.total}', style: TextStyle(color: scheme.outline, fontSize: 12))),
          const Spacer(),
          OutlinedButton.icon(onPressed: () => context.go('/stock-movements'), icon: const Icon(Icons.receipt_long_outlined), label: const Text('Hareketler')),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: () => _openCreate(context), icon: const Icon(Icons.add), label: const Text('Ekle')),
        ]),
      ),
      const _FilterBar(),
      const Expanded(child: _Table()),
      const _Pager(),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, state) {
        if (state.status == WarehouseListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == WarehouseListStatus.error) return _errBox(context, state.error);
        Widget head(String t, int flex) => Expanded(flex: flex, child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.outline, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: scheme.surfaceContainerHighest.withValues(alpha: .4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [head('DEPO', 4), head('TİP', 2), head('ŞEHİR', 3), head('PLAKA', 2), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Depo yok', style: TextStyle(color: scheme.outline)))
                    : ListView.separated(itemCount: state.items.length, separatorBuilder: (_, __) => Divider(height: 1, color: scheme.outlineVariant), itemBuilder: (_, i) => _row(context, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final type = (m['type'] ?? '').toString();
    final color = _typeColors[type] ?? scheme.outline;
    return InkWell(
      onTap: () => context.go('/m/warehouses/${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 4, child: Row(children: [
            CircleAvatar(radius: 17, backgroundColor: color.withValues(alpha: .15), child: Icon(warehouseIcon(type), color: color, size: 18)),
            const SizedBox(width: 11),
            Flexible(child: Text((m['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
          ])),
          Expanded(flex: 2, child: _tag(warehouseTypeLabels[type] ?? type, color)),
          Expanded(flex: 3, child: Text((m['city'] ?? '—').toString(), style: TextStyle(fontSize: 13, color: scheme.outline))),
          Expanded(flex: 2, child: Text((m['vehicle_plate'] ?? '—').toString(), style: TextStyle(fontSize: 13, color: scheme.outline))),
          SizedBox(width: 34, child: Icon(Icons.chevron_right, size: 18, color: scheme.outline)),
        ]),
      ),
    );
  }
}

// MOBILE
class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Depolar'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          IconButton(tooltip: 'Depo hareketleri', icon: const Icon(Icons.receipt_long_outlined), onPressed: () => context.go('/stock-movements')),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => _openCreate(context), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(),
      body: const Column(children: [_FilterBar(), Expanded(child: _Cards())]),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, state) {
        if (state.status == WarehouseListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == WarehouseListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Depo yok', style: TextStyle(color: scheme.outline)));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
          itemCount: state.items.length,
          itemBuilder: (_, i) => _card(context, state.items[i]),
        );
      },
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final type = (m['type'] ?? '').toString();
    final color = _typeColors[type] ?? scheme.outline;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/warehouses/${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Row(children: [
              CircleAvatar(radius: 22, backgroundColor: color.withValues(alpha: .15), child: Icon(warehouseIcon(type), color: color, size: 22)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((m['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text([
                  if ((m['city'] ?? '').toString().isNotEmpty) m['city'],
                  if ((m['vehicle_plate'] ?? '').toString().isNotEmpty) m['vehicle_plate'],
                ].where((e) => (e ?? '').toString().isNotEmpty).join('  ·  '), style: TextStyle(fontSize: 12, color: scheme.outline)),
              ])),
              const SizedBox(width: 8),
              _tag(warehouseTypeLabels[type] ?? type, color),
            ]),
          ),
        ),
      ),
    );
  }
}

Widget _tag(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
    );

Widget _errBox(BuildContext context, String? err) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err ?? 'Hata'),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => context.read<WarehouseListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<WarehouseListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget nav(IconData ic, bool on, VoidCallback cb) => IconButton(visualDensity: VisualDensity.compact, onPressed: on ? cb : null, icon: Icon(ic, size: 20));
        return Container(
          decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outlineVariant))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                Text('$from–$to / ${s.total}', style: TextStyle(fontSize: 12, color: scheme.outline)),
                const Spacer(),
                nav(Icons.chevron_left, s.page > 1, () => cubit.setPage(s.page - 1)),
                Text('${s.page} / ${s.totalPages}', style: const TextStyle(fontWeight: FontWeight.w600)),
                nav(Icons.chevron_right, s.page < s.totalPages, () => cubit.setPage(s.page + 1)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
