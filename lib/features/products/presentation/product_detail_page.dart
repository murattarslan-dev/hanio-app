import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../data/product_repository.dart';
import '../logic/product_detail_cubit.dart';
import '../logic/product_margin.dart';
import '../products_module.dart';
import 'widgets/product_stocks_table.dart';

class ProductDetailPage extends StatelessWidget {
  const ProductDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductDetailCubit(ProductRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<ProductDetailCubit>().load(silent: true),
        child: _View(id: id),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.id});
  final String id;

  Future<void> _changeImage(BuildContext context) async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (file == null || !context.mounted) return;
    final err = await context.read<ProductDetailCubit>().setImage(file);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  /// Urun silinmez: pasife alinir / yeniden aktiflesir (onay penceresiyle).
  Future<void> _toggleActive(
      BuildContext context, Map<String, dynamic> product) async {
    final cubit = context.read<ProductDetailCubit>();
    final passive = product['is_active'] == false;
    final ok = await confirmAction(
      context,
      title: passive ? 'Ürün aktifleştirilsin mi?' : 'Ürün pasife alınsın mı?',
      message: passive
          ? 'Ürün yeniden teklif ve sipariş oluştururken listelenir.'
          : 'Pasif ürün yeni teklif, sipariş ve paket oluştururken listelenmez. '
              'Bu ürünü içeren paketler de pasife alınır (ürün paketten '
              'çıkarılana kadar aktifleştirilemez). Geçmiş siparişler, stok ve '
              'seri kayıtları korunur; "Aktifleştir" ile yeniden açabilirsin.',
      confirmLabel: passive ? 'Aktifleştir' : 'Pasife al',
      destructive: !passive,
    );
    if (!ok || !context.mounted) return;
    final err = await cubit.setActive(passive);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            err ?? (passive ? 'Ürün aktifleştirildi' : 'Ürün pasife alındı'))));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductDetailCubit, ProductDetailState>(
      builder: (context, state) {
        final loaded = state.status == ProductDetailStatus.loaded;
        final cubit = context.read<ProductDetailCubit>();
        final actions = loaded
            ? [
                if (state.busy)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                IconButton(
                    tooltip: 'Düzenle',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => context.goEditProduct(id)),
                IconButton(
                  tooltip: state.product['is_active'] == false
                      ? 'Aktifleştir'
                      : 'Pasife al',
                  icon: Icon(state.product['is_active'] == false
                      ? Icons.check_circle_outline
                      : Icons.block),
                  onPressed: state.busy
                      ? null
                      : () => _toggleActive(context, state.product),
                ),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          ProductDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          ProductDetailStatus.error =>
            HanioError(message: state.error, onRetry: cubit.load),
          ProductDetailStatus.loaded => _content(context, state),
        };
        final name = loaded ? (state.product['name'] ?? '').toString() : '';
        if (isWide(context)) {
          final p = context.palette;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(bottom: BorderSide(color: p.line))),
              child: Row(children: [
                IconButton(
                    tooltip: 'Ürünler',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.goProducts()),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(name.isEmpty ? 'Ürün' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return ShellTitle(
          title: name.isEmpty ? null : name,
          child: Scaffold(
            body: Column(children: [
              PageActionBar(actions: actions),
              Expanded(
                  child: loaded
                      ? RefreshIndicator(
                          onRefresh: () => cubit.load(silent: true),
                          child: body)
                      : body)
            ]),
          ),
        );
      },
    );
  }

  // --------------------------------------------------------------- content

  Widget _content(BuildContext context, ProductDetailState state) {
    final p = state.product;
    final pal = context.palette;
    final wide = isWide(context);

    final price = (p['price'] is num) ? (p['price'] as num).toDouble() : 0.0;
    final cost = (p['cost'] is num) ? (p['cost'] as num).toDouble() : 0.0;
    final cur = (p['currency'] ?? '').toString();
    final costCur = (p['cost_currency'] ?? '').toString();
    // Farkli para biriminde kur olmadan marj hesaplanmaz.
    final margin = productMarginPercent(
        price: price, priceCurrency: cur, cost: cost, costCurrency: costCur);

    final disc = (p['discount_rate'] is num)
        ? (p['discount_rate'] as num).toDouble()
        : 0.0;
    final hasDisc = disc > 0;
    final discPrice = price * (1 - disc / 100);

    final name = (p['name'] ?? '').toString();
    final initials = _initials(name);
    final sub = (p['sku'] ?? '').toString().isNotEmpty
        ? p['sku'].toString()
        : (p['brand'] ?? '').toString();

    // İndirim şeridi (discount_rate varsa)
    Widget? banner;
    if (hasDisc) {
      banner = Container(
        decoration: BoxDecoration(
          color: pal.accentBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: pal.accent),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                color: pal.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: pal.accent)),
            child: Icon(Icons.local_offer_outlined,
                size: 19, color: pal.accentInk),
          ),
          const SizedBox(width: 11),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('%${qty(p['discount_rate'])} indirim',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: pal.accentInk)),
              const SizedBox(height: 2),
              Text('İndirimli satış fiyatı',
                  style: TextStyle(fontSize: 11.5, color: pal.ink2)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(price, currency: cur),
                style: TextStyle(
                    fontSize: 11,
                    color: pal.ink3,
                    decoration: TextDecoration.lineThrough)),
            Text(money(discPrice, currency: cur),
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: pal.accentInk)),
          ]),
        ]),
      );
    }

    // Ürün profil kartı
    final profile =
        _profileCard(context, pal, p, initials, sub, busy: state.busy);

    // KPI (2x2) — gerçek alanlar; stok verisi state'te yok, atlandı
    // IntrinsicHeight: ListView icinde (sinirsiz yukseklik) stretch'in
    // "infinite height" atmasini onler; kutucuklar esit yukseklikte kalir.
    final kpi = Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
              child:
                  _kpiTile(pal, 'Satış Fiyatı', money(price, currency: cur))),
          const SizedBox(width: 10),
          Expanded(
              child:
                  _kpiTile(pal, 'Alış Fiyatı', money(cost, currency: costCur))),
        ]),
      ),
      const SizedBox(height: 10),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
              child: _kpiTile(pal, 'KDV Oranı',
                  p['tax_rate'] == null ? '—' : '%${qty(p['tax_rate'])}')),
          const SizedBox(width: 10),
          Expanded(
              child: _kpiTile(pal, 'Kâr Marjı',
                  margin == null ? '—' : '%${margin.toStringAsFixed(0)}',
                  note: margin == null && price > 0
                      ? 'Alış ve satış para birimi farklı'
                      : null)),
        ]),
      ),
    ]);

    // Ürün Bilgileri
    final info = <(String, String)>[
      ('SKU', (p['sku'] ?? '').toString()),
      ('Barkod', (p['barcode'] ?? '').toString()),
      ('Marka', (p['brand'] ?? '').toString()),
      ('Kategori', (p['category'] ?? '').toString()),
      ('Birim', (p['unit'] ?? '').toString()),
      (
        'Seri / lot takibi',
        switch (p['tracking']) {
          'serial' => 'Seri no (ÜTS)',
          'lot' => 'Lot no (ÜTS)',
          _ => '',
        }
      ),
    ].where((e) => e.$2.isNotEmpty).toList();
    final infoCard = _card(pal,
        label: 'Ürün Bilgileri',
        child: info.isEmpty
            ? Text('—', style: TextStyle(color: pal.ink3))
            : Column(children: [
                for (var i = 0; i < info.length; i++)
                  _infoRow(pal, info[i].$1, info[i].$2,
                      last: i == info.length - 1),
              ]));

    // Fiyatlandırma
    final pricing = <(String, String)>[
      ('Alış fiyatı', money(cost, currency: costCur)),
      ('Satış fiyatı', money(price, currency: cur)),
      ('KDV oranı', p['tax_rate'] == null ? '' : '%${qty(p['tax_rate'])}'),
      (
        'İskonto',
        (p['discount_rate'] == null || p['discount_rate'] == 0)
            ? ''
            : '%${qty(p['discount_rate'])}'
      ),
    ].where((e) => e.$2.isNotEmpty).toList();
    final pricingCard = _card(pal,
        label: 'Fiyatlandırma',
        child: Column(children: [
          for (var i = 0; i < pricing.length; i++)
            _infoRow(pal, pricing[i].$1, pricing[i].$2,
                last: i == pricing.length - 1),
        ]));

    // Depo stokları
    final stocksCard = _card(pal,
        label: 'Depo Stokları',
        child: ProductStocksTable(
          stocks: state.stocks,
          error: state.stocksError,
          onRetry: () => context.read<ProductDetailCubit>().reloadStocks(),
          unit: (p['unit'] ?? '').toString(),
          minLevel: parseNum(p['min_stock_level']) ?? 0,
        ));

    // Açıklama
    final descText = (p['description'] ?? '').toString();
    final descCard = descText.isEmpty
        ? null
        : _card(pal,
            label: 'Açıklama',
            child: Text(descText,
                style: TextStyle(fontSize: 13, height: 1.55, color: pal.ink2)));

    if (wide) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(children: [
                if (banner != null) ...[banner, const SizedBox(height: 12)],
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                      width: 340,
                      child: Column(children: [
                        profile,
                        const SizedBox(height: 12),
                        kpi
                      ])),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(children: [
                      stocksCard,
                      const SizedBox(height: 12),
                      infoCard,
                      const SizedBox(height: 12),
                      pricingCard,
                      if (descCard != null) ...[
                        const SizedBox(height: 12),
                        descCard
                      ],
                    ]),
                  ),
                ]),
              ]),
            ),
          ),
        ],
      );
    }

    // HanioBody: alt bosluk hub/guvenli alana gore; her zaman kaydirilabilir
    // (asagi cekip yenileme).
    return HanioBody(
      gap: 12,
      children: [
        if (banner != null) banner,
        profile,
        kpi,
        stocksCard,
        infoCard,
        pricingCard,
        if (descCard != null) descCard,
      ],
    );
  }

  // --------------------------------------------------------------- pieces

  Widget _profileCard(BuildContext context, AppPalette p,
      Map<String, dynamic> pr, String initials, String sub,
      {bool busy = false}) {
    final url = (pr['image_url'] ?? '').toString();
    Widget initialsBox() => Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(19)),
          alignment: Alignment.center,
          child: Text(initials,
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: p.primaryInk)),
        );
    final avatar = url.isEmpty
        ? initialsBox()
        : ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Image.network(url,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => initialsBox()),
          );

    final tagChips = <Widget>[
      if (pr['is_active'] == true)
        _chip(p, 'Aktif', p.primaryTint, p.primaryInk),
      if (pr['is_active'] == false) _chip(p, 'Pasif', p.surfaceAlt, p.ink3),
      if (pr['is_featured'] == true)
        _chip(p, 'Öne çıkan', p.accentBg, p.accentInk),
      if ((pr['category'] ?? '').toString().isNotEmpty)
        _chip(p, pr['category'].toString(), p.surfaceAlt, p.ink2),
    ];

    return _card(p,
        child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Tooltip(
            message: 'Görseli değiştir',
            child: Semantics(
              button: true,
              label: 'Görseli değiştir',
              child: InkWell(
                borderRadius: BorderRadius.circular(19),
                onTap: busy ? null : () => _changeImage(context),
                child: Stack(clipBehavior: Clip.none, children: [
                  avatar,
                  if (busy)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: p.surface.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(19)),
                        child: const Center(
                            child: SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))),
                      ),
                    ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: p.primary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.surface, width: 2),
                      ),
                      child: Icon(Icons.photo_camera_outlined,
                          size: 12, color: p.onPrimary),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text((pr['name'] ?? '').toString(),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(sub,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.ink3)),
          ],
          if (tagChips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: tagChips),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.goEditProduct(id),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Düzenle'),
            ),
          ),
        ]));
  }

  Widget _kpiTile(AppPalette p, String label, String value, {String? note}) =>
      Container(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line),
          boxShadow: p.shadowSm,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: p.ink3, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface,
                    letterSpacing: -.3)),
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note, style: TextStyle(fontSize: 11, color: p.ink3)),
          ],
        ]),
      );

  Widget _card(AppPalette p, {String? label, required Widget child}) =>
      Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line),
          boxShadow: p.shadowSm,
        ),
        padding: const EdgeInsets.all(18),
        child: label == null
            ? child
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _sectionLabel(p, label),
                const SizedBox(height: 8),
                child,
              ]),
      );

  Widget _sectionLabel(AppPalette p, String t) => Text(t.toUpperCase(),
      style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: p.ink3));

  Widget _infoRow(AppPalette p, String label, String value,
          {bool last = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: last
            ? null
            : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Expanded(
              child:
                  Text(label, style: TextStyle(fontSize: 13, color: p.ink3))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
          ),
        ]),
      );

  Widget _chip(AppPalette p, String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
      );

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final w = parts.first;
      return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
    }
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }
}
