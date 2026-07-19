import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../data/product_repository.dart';
import '../logic/product_list_cubit.dart';
import 'widgets/product_filter_sheet.dart';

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

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<ProductListCubit>();
  final s = cubit.state;
  final result = await showProductFilter(context, current: s.filter, categories: s.categories, brands: s.brands);
  if (result != null) cubit.applyFilter(result);
}

Widget _search(BuildContext context) => TextField(
      onSubmitted: (q) => context.read<ProductListCubit>().load(q),
      decoration: const InputDecoration(isDense: true, hintText: 'Ara', prefixIcon: Icon(Icons.search)),
    );

Widget _thumb(BuildContext context, String url, double size) {
  final scheme = Theme.of(context).colorScheme;
  return ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: url.isEmpty
        ? Container(width: size, height: size, color: scheme.surfaceContainerHighest, child: Icon(Icons.inventory_2_outlined, size: size * .45, color: scheme.outline))
        : Image.network(url, width: size, height: size, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(width: size, height: size, color: scheme.surfaceContainerHighest, child: Icon(Icons.broken_image_outlined, size: size * .4, color: scheme.outline))),
  );
}

// ------------------------------------------------------------- filter bar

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
          icon: Badge(isLabelVisible: f.activeCount > 0, label: Text('${f.activeCount}'), child: const Icon(Icons.tune, size: 18)),
          label: const Text('Filtrele'),
        ),
        const SizedBox(width: 8),
        Expanded(child: ListView(scrollDirection: Axis.horizontal, children: [
          ...chips,
          if (chips.isNotEmpty) TextButton(onPressed: cubit.clearFilters, child: const Text('Temizle')),
        ])),
      ]),
    );
  }
}

// ------------------------------------------------------------- DESKTOP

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
          Text('Ürünler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<ProductListCubit, ProductListState>(builder: (_, s) => Text('· ${s.total} ürün', style: TextStyle(color: scheme.outline, fontSize: 12))),
          const Spacer(),
          SizedBox(width: 240, child: _search(context)),
          const SizedBox(width: 8),
          ImportExportMenu(basePath: '/products', fileBase: 'urunler', onImported: () => context.read<ProductListCubit>().load()),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: () => context.go('/m/products/new'), icon: const Icon(Icons.add), label: const Text('Ekle')),
        ]),
      ),
      const _FilterBar(),
      const Expanded(child: _Table()),
      const _Pager(compact: false),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, state) {
        if (state.status == ProductListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == ProductListStatus.error) return _errBox(context, state.error);
        Widget head(String t, int flex, {bool r = false}) => Expanded(flex: flex, child: Text(t, textAlign: r ? TextAlign.right : TextAlign.left, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.outline, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: scheme.surfaceContainerHighest.withValues(alpha: .4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [head('ÜRÜN', 4), head('MARKA', 2), head('KATEGORİ', 2), head('SATIŞ', 2, r: true), head('ALIŞ', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Ürün yok', style: TextStyle(color: scheme.outline)))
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
    final cur = (m['currency'] ?? '').toString();
    return InkWell(
      onTap: () => context.go('/m/products/${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 4, child: Row(children: [
            _thumb(context, (m['image_url'] ?? '').toString(), 40),
            const SizedBox(width: 11),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((m['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              if ((m['sku'] ?? '').toString().isNotEmpty) Text(m['sku'].toString(), style: TextStyle(fontSize: 11.5, color: scheme.outline)),
            ])),
          ])),
          Expanded(flex: 2, child: Text((m['brand'] ?? '—').toString(), style: const TextStyle(fontSize: 13))),
          Expanded(flex: 2, child: Text((m['category'] ?? '—').toString(), style: TextStyle(fontSize: 13, color: scheme.outline))),
          Expanded(flex: 2, child: Text(money(m['price'], currency: cur), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
          Expanded(flex: 2, child: Text(money(m['cost'], currency: (m['cost_currency'] ?? '').toString()), textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, color: scheme.outline))),
          SizedBox(width: 34, child: Icon(Icons.chevron_right, size: 18, color: scheme.outline)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- MOBILE

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ürünler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [ImportExportMenu(basePath: '/products', fileBase: 'urunler', onImported: () => context.read<ProductListCubit>().load())],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => context.go('/m/products/new'), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(compact: true),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 2), child: _search(context)),
        const _FilterBar(),
        const Expanded(child: _Cards()),
      ]),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, state) {
        if (state.status == ProductListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == ProductListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Ürün yok', style: TextStyle(color: scheme.outline)));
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
    final cur = (m['currency'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/products/${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Row(children: [
              _thumb(context, (m['image_url'] ?? '').toString(), 56),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((m['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text([
                  if ((m['sku'] ?? '').toString().isNotEmpty) m['sku'],
                  if ((m['brand'] ?? '').toString().isNotEmpty) m['brand'],
                ].join('  ·  '), style: TextStyle(fontSize: 12, color: scheme.outline)),
                const SizedBox(height: 8),
                Row(children: [
                  Text(money(m['price'], currency: cur), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const Spacer(),
                  Text('Alış: ${money(m['cost'], currency: (m['cost_currency'] ?? '').toString())}', style: TextStyle(fontSize: 12, color: scheme.outline)),
                ]),
              ])),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- shared

Widget _errBox(BuildContext context, String? err) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err ?? 'Hata'),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => context.read<ProductListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<ProductListCubit>();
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
                Text(compact ? '$from–$to / ${s.total}' : '$from–$to / ${s.total} ürün', style: TextStyle(fontSize: 12, color: scheme.outline)),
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
