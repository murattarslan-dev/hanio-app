import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../../bundles/bundles_module.dart';
import '../data/product_repository.dart';
import '../logic/product_list_cubit.dart';
import '../products_module.dart';
import 'widgets/product_filter_sheet.dart';

class ProductsListPage extends StatelessWidget {
  const ProductsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductListCubit(ProductRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<ProductListCubit>().load(),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<ProductListCubit>();
  final s = cubit.state;
  final result = await showProductFilter(context,
      current: s.filter, categories: s.categories, brands: s.brands);
  if (result != null) cubit.applyFilter(result);
}

Widget _search(BuildContext context) => TextField(
      onSubmitted: (q) => context.read<ProductListCubit>().load(q),
      decoration: const InputDecoration(
          isDense: true, hintText: 'Ara', prefixIcon: Icon(Icons.search)),
    );

String _initials(String name) {
  final t = name.trim();
  if (t.isEmpty) return '?';
  final parts = t.split(RegExp(r'\s+'));
  if (parts.length == 1) {
    final w = parts.first;
    return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
  }
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

Widget _thumb(BuildContext context, String url, double size) {
  final p = context.palette;
  return ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: url.isEmpty
        ? Container(
            width: size,
            height: size,
            color: p.surfaceAlt,
            child: Icon(Icons.inventory_2_outlined,
                size: size * .45, color: p.ink3))
        : Image.network(url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
                width: size,
                height: size,
                color: p.surfaceAlt,
                child: Icon(Icons.broken_image_outlined,
                    size: size * .4, color: p.ink3))),
  );
}

// ------------------------------------------------------------- filter bar

class _FilterBar extends StatelessWidget {
  const _FilterBar();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = context.select((ProductListCubit c) => c.state.filter);
    final cubit = context.read<ProductListCubit>();

    final chips = <Widget>[];
    void chip(String label, VoidCallback onClear) => chips.add(Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: onClear,
            child: Container(
              padding:
                  const EdgeInsets.only(left: 11, right: 7, top: 6, bottom: 6),
              decoration: BoxDecoration(
                  color: p.primaryTint,
                  borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: p.primaryInk)),
                const SizedBox(width: 4),
                Icon(Icons.close, size: 14, color: p.primaryInk),
              ]),
            ),
          ),
        ));
    if (f.category != null) {
      chip(f.category!, () => cubit.applyFilter(f.copyWith(category: null)));
    }
    if (f.brand != null) {
      chip(f.brand!, () => cubit.applyFilter(f.copyWith(brand: null)));
    }
    if (f.priceMin != null) {
      chip('≥ ${f.priceMin!.toStringAsFixed(0)}',
          () => cubit.applyFilter(f.copyWith(priceMin: null)));
    }
    if (f.priceMax != null) {
      chip('≤ ${f.priceMax!.toStringAsFixed(0)}',
          () => cubit.applyFilter(f.copyWith(priceMax: null)));
    }

    return SizedBox(
      height: 44,
      child: Row(children: [
        const SizedBox(width: 16),
        GestureDetector(
          onTap: () => _openFilter(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: p.line2),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.tune, size: 16, color: p.ink2),
              const SizedBox(width: 6),
              Text('Filtrele',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: p.ink2)),
              if (f.activeCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                      color: p.primary,
                      borderRadius: BorderRadius.circular(999)),
                  child: Text('${f.activeCount}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                ),
              ],
            ]),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ListView(scrollDirection: Axis.horizontal, children: [
            ...chips,
            if (chips.isNotEmpty)
              TextButton(
                  onPressed: cubit.clearFilters, child: const Text('Temizle')),
            const SizedBox(width: 8),
          ]),
        ),
      ]),
    );
  }
}

// --------------------------------------------------- category quick chips

class _CategoryChips extends StatelessWidget {
  const _CategoryChips();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cats = context.select((ProductListCubit c) => c.state.categories);
    final sel = context.select((ProductListCubit c) => c.state.filter.category);
    if (cats.isEmpty) return const SizedBox.shrink();
    final cubit = context.read<ProductListCubit>();
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final c = cats[i].toString();
          final on = c == sel;
          return GestureDetector(
            onTap: () => cubit.applyFilter(
                cubit.state.filter.copyWith(category: on ? null : c)),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: on ? p.primary : p.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: on ? p.primary : p.line2),
              ),
              child: Text(
                c,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: on ? Colors.white : p.ink2),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------- DESKTOP

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Text('Ürünler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<ProductListCubit, ProductListState>(
              builder: (_, s) => Text('· ${s.total} ürün',
                  style: TextStyle(color: p.ink3, fontSize: 12))),
          const Spacer(),
          SizedBox(width: 240, child: _search(context)),
          const SizedBox(width: 8),
          ImportExportMenu(
              basePath: '/products',
              fileBase: 'urunler',
              onImported: () => context.read<ProductListCubit>().load()),
          const SizedBox(width: 8),
          OutlinedButton.icon(
              onPressed: () => context.goBundles(),
              icon: const Icon(Icons.widgets_outlined, size: 18),
              label: const Text('Paketler')),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: () => context.goNewProduct(),
              icon: const Icon(Icons.add),
              label: const Text('Ekle')),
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
    final p = context.palette;
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, state) {
        if (state.status == ProductListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == ProductListStatus.error) {
          return _errBox(context, state.error);
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
            flex: flex,
            child: Text(t,
                textAlign: r ? TextAlign.right : TextAlign.left,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.ink3,
                    letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: p.surfaceAlt,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  head('ÜRÜN', 4),
                  head('MARKA', 2),
                  head('KATEGORİ', 2),
                  head('SATIŞ', 2, r: true),
                  head('ALIŞ', 2, r: true),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(
                        child:
                            Text('Ürün yok', style: TextStyle(color: p.ink3)))
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: p.line),
                        itemBuilder: (_, i) => _row(context, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final cur = (m['currency'] ?? '').toString();
    return InkWell(
      onTap: () => context.goProductDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 4,
              child: Row(children: [
                _thumb(context, (m['image_url'] ?? '').toString(), 40),
                const SizedBox(width: 11),
                Flexible(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Row(children: [
                        Flexible(
                            child: Text((m['name'] ?? '').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: p.onSurface))),
                        if (m['is_active'] == false) ...[
                          const SizedBox(width: 6),
                          _passiveTag(p)
                        ],
                      ]),
                      if ((m['sku'] ?? '').toString().isNotEmpty)
                        Text(m['sku'].toString(),
                            style: TextStyle(fontSize: 11.5, color: p.ink3)),
                    ])),
              ])),
          Expanded(
              flex: 2,
              child: Text((m['brand'] ?? '—').toString(),
                  style: TextStyle(fontSize: 13, color: p.onSurface))),
          Expanded(
              flex: 2,
              child: Text((m['category'] ?? '—').toString(),
                  style: TextStyle(fontSize: 13, color: p.ink3))),
          Expanded(
              flex: 2,
              child: Text(money(m['price'], currency: cur),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: p.onSurface))),
          Expanded(
              flex: 2,
              child: Text(
                  money(m['cost'],
                      currency: (m['cost_currency'] ?? '').toString()),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 12.5, color: p.ink3))),
          SizedBox(
              width: 34,
              child: Icon(Icons.chevron_right, size: 18, color: p.ink3)),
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
      body: ShellAppBarActions(
        actions: () =>
            [ShellAddAction(onPressed: () => context.goNewProduct())],
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              Expanded(child: _search(context)),
              const SizedBox(width: 4),
              IconButton(
                  tooltip: 'Paketler',
                  onPressed: () => context.goBundles(),
                  icon: const Icon(Icons.widgets_outlined)),
              ImportExportMenu(
                  basePath: '/products',
                  fileBase: 'urunler',
                  onImported: () => context.read<ProductListCubit>().load()),
            ]),
          ),
          const _FilterBar(),
          const SizedBox(height: 6),
          const _CategoryChips(),
          const SizedBox(height: 8),
          const Expanded(child: _Cards()),
        ]),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, state) {
        if (state.status == ProductListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == ProductListStatus.error) {
          return _errBox(context, state.error);
        }
        if (state.items.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
            children: [_emptyBox(context)],
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 116),
          itemCount: state.items.length + 1,
          itemBuilder: (_, i) {
            if (i == state.items.length) {
              return const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: _Pager(compact: true));
            }
            return _card(context, state.items[i]);
          },
        );
      },
    );
  }

  Widget _emptyBox(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 34),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line2),
      ),
      child: Column(children: [
        Text('Henüz ürün yok',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 15, color: p.onSurface)),
        const SizedBox(height: 5),
        Text('İlk ürünü ekle.', style: TextStyle(fontSize: 13, color: p.ink3)),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: () => context.goNewProduct(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
                color: p.primary, borderRadius: BorderRadius.circular(11)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.add, size: 16, color: Colors.white),
              SizedBox(width: 7),
              Text('Yeni Ürün',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: Colors.white)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final cur = (m['currency'] ?? '').toString();
    final sub = [
      if ((m['sku'] ?? '').toString().isNotEmpty) m['sku'].toString(),
      if ((m['brand'] ?? '').toString().isNotEmpty) m['brand'].toString(),
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => context.goProductDetail('${m['id']}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: p.primaryTint,
                  borderRadius: BorderRadius.circular(13)),
              child: Text(_initials((m['name'] ?? '').toString()),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: p.primaryInk)),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Row(children: [
                    Flexible(
                        child: Text((m['name'] ?? '').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: p.onSurface))),
                    if (m['is_active'] == false) ...[
                      const SizedBox(width: 6),
                      _passiveTag(p)
                    ],
                  ]),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.ink3)),
                  ],
                ])),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(m['price'], currency: cur),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: p.onSurface)),
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(999)),
                child: Text(
                    'Alış ${money(m['cost'], currency: (m['cost_currency'] ?? '').toString())}',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: p.ink2)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- shared

Widget _errBox(BuildContext context, String? err) {
  final p = context.palette;
  return Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.error_outline, color: p.danger, size: 34),
      const SizedBox(height: 10),
      Text(err ?? 'Hata', style: TextStyle(color: p.onSurface)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<ProductListCubit>().load(),
          child: const Text('Tekrar dene')),
    ]),
  );
}

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<ProductListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget nav(IconData ic, bool on, VoidCallback cb) => IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: on ? cb : null,
            icon: Icon(ic, size: 20));
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(children: [
            Text(
                compact
                    ? '$from–$to / ${s.total}'
                    : '$from–$to / ${s.total} ürün',
                style: TextStyle(fontSize: 12, color: p.ink3)),
            const Spacer(),
            nav(Icons.chevron_left, s.page > 1,
                () => cubit.setPage(s.page - 1)),
            Text('${s.page} / ${s.totalPages}',
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
            nav(Icons.chevron_right, s.page < s.totalPages,
                () => cubit.setPage(s.page + 1)),
          ]),
        );
      },
    );
  }
}

/// Pasif urun etiketi (urun silinmez; pasif urun teklif secicilerinde yok).
Widget _passiveTag(AppPalette p) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
          color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
      child: Text('Pasif',
          style: TextStyle(
              fontSize: 10.5, fontWeight: FontWeight.w800, color: p.ink3)),
    );
