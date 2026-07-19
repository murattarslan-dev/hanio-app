import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/product_repository.dart';
import '../logic/product_list_cubit.dart';
import 'widgets/product_filter_sheet.dart';

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<ProductListCubit>();
  final s = cubit.state;
  final result = await showProductFilter(context,
      current: s.filter, categories: s.categories, brands: s.brands);
  if (result != null) cubit.applyFilter(result);
}

class ProductsListPage extends StatelessWidget {
  const ProductsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductListCubit(ProductRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cfg = moduleByKey('products')!;
  final repo = ProductRepository();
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
  if (context.mounted) context.read<ProductListCubit>().load();
}

Widget _searchField(BuildContext context) => TextField(
      onSubmitted: (q) => context.read<ProductListCubit>().load(q),
      decoration: const InputDecoration(isDense: true, hintText: 'Ara', prefixIcon: Icon(Icons.search)),
    );

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Urunler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          ImportExportMenu(
            basePath: '/products',
            fileBase: 'urunler',
            onImported: () => context.read<ProductListCubit>().load(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 4), child: _searchField(context)),
        const _FilterBar(),
        const Expanded(child: _List()),
      ]),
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
          Text('Urunler', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          SizedBox(width: 260, child: _searchField(context)),
          const SizedBox(width: 8),
          ImportExportMenu(
            basePath: '/products',
            fileBase: 'urunler',
            onImported: () => context.read<ProductListCubit>().load(),
          ),
          const SizedBox(width: 8),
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

  @override
  Widget build(BuildContext context) {
    final f = context.select((ProductListCubit c) => c.state.filter);
    final cubit = context.read<ProductListCubit>();
    final chips = <Widget>[];
    void chip(String label, VoidCallback onClear) => chips.add(Padding(
          padding: const EdgeInsets.only(right: 8),
          child: InputChip(label: Text(label), onDeleted: onClear, visualDensity: VisualDensity.compact),
        ));
    if (f.category != null) chip(f.category!, () => cubit.applyFilter(f.copyWith(category: null)));
    if (f.brand != null) chip(f.brand!, () => cubit.applyFilter(f.copyWith(brand: null)));
    if (f.priceMin != null) chip('≥ ${f.priceMin!.toStringAsFixed(0)}', () => cubit.applyFilter(f.copyWith(priceMin: null)));
    if (f.priceMax != null) chip('≤ ${f.priceMax!.toStringAsFixed(0)}', () => cubit.applyFilter(f.copyWith(priceMax: null)));

    return SizedBox(
      height: 48,
      child: Row(children: [
        const SizedBox(width: 12),
        OutlinedButton.icon(
          onPressed: () => _openFilter(context),
          icon: Badge(
            isLabelVisible: f.activeCount > 0,
            label: Text('${f.activeCount}'),
            child: const Icon(Icons.tune, size: 18),
          ),
          label: const Text('Filtrele'),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ListView(scrollDirection: Axis.horizontal, children: [
            ...chips,
            if (chips.isNotEmpty)
              TextButton(onPressed: cubit.clearFilters, child: const Text('Temizle')),
          ]),
        ),
      ]),
    );
  }
}

class _List extends StatelessWidget {
  const _List();

  Widget _thumb(BuildContext context, String url) {
    if (url.isEmpty) {
      return const CircleAvatar(child: Icon(Icons.inventory_2_outlined, size: 20));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(url, width: 44, height: 44, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const CircleAvatar(child: Icon(Icons.image_not_supported_outlined, size: 18))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, state) {
        switch (state.status) {
          case ProductListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case ProductListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<ProductListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case ProductListStatus.loaded:
            if (state.items.isEmpty) {
              return Center(
                  child: Text('Urun yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<ProductListCubit>().load(),
              child: ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = state.items[i];
                  return ListTile(
                    leading: _thumb(context, (m['image_url'] ?? '').toString()),
                    title: Text((m['name'] ?? '').toString()),
                    subtitle: Text([
                      if ((m['sku'] ?? '').toString().isNotEmpty) m['sku'],
                      money(m['price'], currency: (m['currency'] ?? '').toString()),
                      if ((m['brand'] ?? '').toString().isNotEmpty) m['brand'],
                    ].join('  ·  ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/m/products/${m['id']}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
