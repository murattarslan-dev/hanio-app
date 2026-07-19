import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_list_cubit.dart';

const warehouseTypeLabels = {'main': 'Merkez', 'vehicle': 'Arac', 'store': 'Magaza'};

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
  await openCrudForm(
    context,
    config: cfg,
    onSave: (b) async {
      try {
        await repo.create(b);
        return null;
      } catch (e) {
        return apiErrorMessage(e);
      }
    },
  );
  if (context.mounted) context.read<WarehouseListCubit>().load();
}

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Depolar'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          IconButton(
            tooltip: 'Depo hareketleri',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.go('/stock-movements'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: const Column(children: [_FilterBar(), Expanded(child: _List())]),
    );
  }
}

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(children: [
          Text('Depolar', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () => context.go('/stock-movements'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Hareketler'),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () => _openCreate(context),
            icon: const Icon(Icons.add),
            label: const Text('Ekle'),
          ),
        ]),
      ),
      const _FilterBar(),
      const Expanded(child: _List()),
    ]);
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();
  static const _filters = [('', 'Tumu'), ('main', 'Merkez'), ('vehicle', 'Arac'), ('store', 'Magaza')];
  @override
  Widget build(BuildContext context) {
    final current = context.select((WarehouseListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (final f in _filters)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f.$2),
              selected: current == f.$1,
              onSelected: (_) => context.read<WarehouseListCubit>().setFilter(f.$1),
            ),
          ),
      ]),
    );
  }
}

class _List extends StatelessWidget {
  const _List();
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, state) {
        switch (state.status) {
          case WarehouseListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case WarehouseListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<WarehouseListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case WarehouseListStatus.loaded:
            if (state.items.isEmpty) {
              return Center(
                  child: Text('Depo yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<WarehouseListCubit>().load(),
              child: ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = state.items[i];
                  final type = (m['type'] ?? '').toString();
                  return ListTile(
                    leading: CircleAvatar(child: Icon(warehouseIcon(type), size: 20)),
                    title: Text((m['name'] ?? '').toString()),
                    subtitle: Text([
                      warehouseTypeLabels[type] ?? type,
                      if ((m['city'] ?? '').toString().isNotEmpty) m['city'],
                      if ((m['vehicle_plate'] ?? '').toString().isNotEmpty) m['vehicle_plate'],
                    ].join('  ·  ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/m/warehouses/${m['id']}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
