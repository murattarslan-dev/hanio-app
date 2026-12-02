import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/hub_inset.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/import_export_menu.dart';
import '../../bundles/bundles_module.dart';
import '../data/product_repository.dart';
import '../logic/product_list_cubit.dart';
import '../products_module.dart';
import 'widgets/product_filter_sheet.dart';
import '../../../l10n/l10n.dart';

class ProductsListPage extends StatelessWidget {
  const ProductsListPage({super.key, this.lowStock = false});

  /// true: liste "Kritik stok" filtresiyle acilir (dashboard KPI).
  final bool lowStock;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductListCubit(ProductRepository(),
          filter: ProductFilter(lowStock: lowStock)),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<ProductListCubit>().load(silent: true),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<ProductListCubit>();
  if (cubit.state.facetsError != null) {
    await cubit.loadFacets();
    final err = cubit.state.facetsError;
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.productsFacetsLoadFailed(err))));
    }
  }
  if (!context.mounted) return;
  final s = cubit.state;
  final result = await showProductFilter(context,
      current: s.filter, categories: s.categories, brands: s.brands);
  if (result != null) cubit.applyFilter(result);
}

/// Arama kutusu. Anahtar arama metnine bagli: filtreler temizlenince kutu da
/// bosalir.
class _Search extends StatelessWidget {
  const _Search();
  @override
  Widget build(BuildContext context) {
    final q = context.select((ProductListCubit c) => c.state.filter.q);
    return TextFormField(
      key: ValueKey('product-q-$q'),
      initialValue: q,
      textInputAction: TextInputAction.search,
      onFieldSubmitted: (v) => context.read<ProductListCubit>().search(v),
      decoration: InputDecoration(
          isDense: true,
          hintText: context.l10n.productsSearchHint,
          prefixIcon: const Icon(Icons.search)),
    );
  }
}

/// Mobil liste alt boslugu: hub (varsa) + guvenli alan; sabit 116 yerine.
double _listBottom(BuildContext context) {
  final hub = HubInset.of(context);
  return hub > 0 ? hub + 24 : 24 + MediaQuery.viewPaddingOf(context).bottom;
}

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

/// Urun gorseli; gorsel yoksa (ya da acilamazsa) [name] verildiyse bas harfler,
/// verilmediyse kutu ikonu.
Widget _thumb(BuildContext context, String url, double size,
    {String? name, double radius = 10}) {
  final p = context.palette;
  Widget placeholder() => name == null
      ? Container(
          width: size,
          height: size,
          color: p.surfaceAlt,
          child:
              Icon(Icons.inventory_2_outlined, size: size * .45, color: p.ink3))
      : Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          color: p.primaryTint,
          child: Text(_initials(name),
              style: context.type.body
                  .copyWith(fontWeight: FontWeight.w800, color: p.primaryInk)));
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: url.isEmpty
        ? placeholder()
        : Image.network(url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => name != null
                ? placeholder()
                : Container(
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
          child: Semantics(
            button: true,
            label: context.l10n.productsRemoveFilter(label),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: onClear,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.only(
                      left: 11, right: 7, top: 6, bottom: 6),
                  decoration: BoxDecoration(
                      color: p.primaryTint,
                      borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(label,
                        style: context.type.caption.copyWith(
                            fontWeight: FontWeight.w800, color: p.primaryInk)),
                    const SizedBox(width: 4),
                    Icon(Icons.close, size: 14, color: p.primaryInk),
                  ]),
                ),
              ),
            ),
          ),
        ));
    if (f.category != null) {
      chip(f.category!, () => cubit.applyFilter(f.copyWith(category: null)));
    }
    if (f.brand != null) {
      chip(f.brand!, () => cubit.applyFilter(f.copyWith(brand: null)));
    }
    // Fiyat filtresi urunun kendi para biriminde karsilastirilir (API).
    if (f.priceMin != null) {
      chip(context.l10n.productsFilterPriceMin(qty(f.priceMin)),
          () => cubit.applyFilter(f.copyWith(priceMin: null)));
    }
    if (f.priceMax != null) {
      chip(context.l10n.productsFilterPriceMax(qty(f.priceMax)),
          () => cubit.applyFilter(f.copyWith(priceMax: null)));
    }

    return SizedBox(
      height: 44,
      child: Row(children: [
        const SizedBox(width: 16),
        Semantics(
          button: true,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _openFilter(context),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.line2),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.tune, size: 16, color: p.ink2),
                  const SizedBox(width: 6),
                  Text(context.l10n.productsFilterButton,
                      style: context.type.label
                          .copyWith(fontWeight: FontWeight.w800)),
                  if (f.activeCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                          color: p.primary,
                          borderRadius: BorderRadius.circular(999)),
                      child: Text('${f.activeCount}',
                          style: context.type.micro.copyWith(
                              fontWeight: FontWeight.w800, color: p.onPrimary)),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ListView(scrollDirection: Axis.horizontal, children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(context.l10n.productsLowStockChip),
                avatar: Icon(Icons.warning_amber_rounded,
                    size: 16, color: f.lowStock ? p.onPrimary : p.ink2),
                showCheckmark: false,
                selected: f.lowStock,
                selectedColor: p.primary,
                backgroundColor: p.surface,
                side: BorderSide(color: f.lowStock ? p.primary : p.line2),
                labelStyle: context.type.label.copyWith(
                    fontWeight: FontWeight.w800,
                    color: f.lowStock ? p.onPrimary : p.ink2),
                tooltip: context.l10n.productsLowStockTooltip,
                onSelected: (_) => cubit.toggleLowStock(),
              ),
            ),
            ...chips,
            if (chips.isNotEmpty)
              TextButton(
                  onPressed: cubit.clearFilters,
                  child: Text(context.l10n.productsFilterClear)),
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
      height: 44, // dokunma hedefi >= 44 dp
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final c = cats[i].toString();
          final on = c == sel;
          return Semantics(
            button: true,
            selected: on,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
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
                    style: context.type.label.copyWith(
                        fontWeight: FontWeight.w800,
                        color: on ? p.onPrimary : p.ink2),
                  ),
                ),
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
          Text(context.l10n.productsListTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<ProductListCubit, ProductListState>(
              builder: (_, s) => Text(context.l10n.productsListCount(s.total),
                  style: context.type.caption)),
          const Spacer(),
          const SizedBox(width: 240, child: _Search()),
          const SizedBox(width: 8),
          ImportExportMenu(
              basePath: '/products',
              fileBase: 'urunler',
              onImported: () =>
                  context.read<ProductListCubit>().load(silent: true)),
          const SizedBox(width: 8),
          OutlinedButton.icon(
              onPressed: () => context.goBundles(),
              icon: const Icon(Icons.widgets_outlined, size: 18),
              label: Text(context.l10n.productsBundlesLink)),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: () => context.goNewProduct(),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.productsAddButton)),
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
                style: context.type.micro
                    .copyWith(fontWeight: FontWeight.w700, letterSpacing: .4)));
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
                  head(context.l10n.productsColProduct, 4),
                  head(context.l10n.productsColBrand, 2),
                  head(context.l10n.productsColCategory, 2),
                  head(context.l10n.productsColSale, 2, r: true),
                  head(context.l10n.productsColCost, 2, r: true),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [_empty(context, state)])
                    : ListView.separated(
                        // Sayfa/filtre degisince liste basa doner.
                        key: ValueKey(
                            'products-${state.page}-${state.filter.hashCode}'),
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
                          _passiveTag(context, p)
                        ],
                      ]),
                      if ((m['sku'] ?? '').toString().isNotEmpty)
                        Text(m['sku'].toString(), style: context.type.caption),
                    ])),
              ])),
          Expanded(
              flex: 2,
              child: Text((m['brand'] ?? '—').toString(),
                  style: context.type.bodySm.copyWith(color: p.onSurface))),
          Expanded(
              flex: 2,
              child: Text((m['category'] ?? '—').toString(),
                  style: context.type.bodySm.copyWith(color: p.ink3))),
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
                  style: context.type.label
                      .copyWith(fontWeight: FontWeight.w400, color: p.ink3))),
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
              const Expanded(child: _Search()),
              const SizedBox(width: 4),
              IconButton(
                  tooltip: context.l10n.productsBundlesLink,
                  onPressed: () => context.goBundles(),
                  icon: const Icon(Icons.widgets_outlined)),
              ImportExportMenu(
                  basePath: '/products',
                  fileBase: 'urunler',
                  onImported: () =>
                      context.read<ProductListCubit>().load(silent: true)),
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
        final cubit = context.read<ProductListCubit>();
        if (state.status == ProductListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final bottom = _listBottom(context);
        final Widget list;
        if (state.status == ProductListStatus.error) {
          list = ListView(
            padding: EdgeInsets.fromLTRB(16, 40, 16, bottom),
            children: [_errBox(context, state.error)],
          );
        } else if (state.items.isEmpty) {
          list = ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
            children: [_empty(context, state)],
          );
        } else {
          list = ListView.builder(
            // Sayfa/filtre degisince liste basa doner.
            key: ValueKey('products-${state.page}-${state.filter.hashCode}'),
            padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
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
        }
        return RefreshIndicator(
            onRefresh: () => cubit.load(silent: true), child: list);
      },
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
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: p.shadowSm,
        ),
        child: Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: p.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.goProductDetail('${m['id']}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(children: [
                _thumb(context, (m['image_url'] ?? '').toString(), 44,
                    name: (m['name'] ?? '').toString(), radius: 13),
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
                                style: context.type.button)),
                        if (m['is_active'] == false) ...[
                          const SizedBox(width: 6),
                          _passiveTag(context, p)
                        ],
                      ]),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.caption),
                      ],
                    ])),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(money(m['price'], currency: cur),
                      style: context.type.bodySm.copyWith(
                          fontWeight: FontWeight.w800, color: p.onSurface)),
                  const SizedBox(height: 5),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                        color: p.surfaceAlt,
                        borderRadius: BorderRadius.circular(999)),
                    child: Text(
                        context.l10n.productsCardCost(money(m['cost'],
                            currency: (m['cost_currency'] ?? '').toString())),
                        style: context.type.caption.copyWith(
                            fontWeight: FontWeight.w800, color: p.ink2)),
                  ),
                ]),
              ]),
            ),
          ),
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
      Text(err ?? context.l10n.productsErrorFallback,
          style: TextStyle(color: p.onSurface)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<ProductListCubit>().load(),
          child: Text(context.l10n.commonRetry)),
    ]),
  );
}

/// Bos liste: arama/filtre aktifse "Sonuç yok" + temizle; degilse ilk urun CTA.
Widget _empty(BuildContext context, ProductListState state) {
  final cubit = context.read<ProductListCubit>();
  if (state.filter.any) return HanioNoResults(onClear: cubit.clearAll);
  return HanioEmptyState(
    icon: Icons.inventory_2_outlined,
    title: context.l10n.productsEmptyTitle,
    subtitle: context.l10n.productsEmptySubtitle,
    action: HanioButton(context.l10n.productsNewButton,
        icon: Icons.add, onPressed: () => context.goNewProduct()),
  );
}

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductListCubit, ProductListState>(
      builder: (context, s) => HanioPager(
        page: s.page,
        pageSize: s.pageSize,
        total: s.total,
        inline: compact,
        noun: compact ? '' : context.l10n.productsPagerNoun,
        onPage: context.read<ProductListCubit>().setPage,
      ),
    );
  }
}

/// Pasif urun etiketi (urun silinmez; pasif urun teklif secicilerinde yok).
Widget _passiveTag(BuildContext context, AppPalette p) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
          color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
      child: Text(context.l10n.productsStatusPassive,
          style: HanioType(p).micro.copyWith(fontWeight: FontWeight.w800)),
    );
