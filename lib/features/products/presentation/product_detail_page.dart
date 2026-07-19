import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../data/product_repository.dart';
import '../logic/product_detail_cubit.dart';

const _brand = Color(0xFF0F6E56);
const _green = Color(0xFF059669);
const _amber = Color(0xFFD97706);
const _red = Color(0xFFDC2626);

class ProductDetailPage extends StatelessWidget {
  const ProductDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductDetailCubit(ProductRepository(), id),
      child: _View(id: id),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.id});
  final String id;

  Future<void> _changeImage(BuildContext context) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (file == null || !context.mounted) return;
    final err = await context.read<ProductDetailCubit>().setImage(file);
    if (err != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu ürün kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<ProductDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.go('/m/products');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductDetailCubit, ProductDetailState>(
      builder: (context, state) {
        final loaded = state.status == ProductDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => context.go('/m/products/$id/edit')),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          ProductDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          ProductDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          ProductDetailStatus.loaded => _content(context, state.product),
        };
        if (isWide(context)) {
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/products')),
                const SizedBox(width: 6),
                Text('Ürün', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Ürün'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/products')), actions: actions),
          body: body,
        );
      },
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> p) {
    final wide = isWide(context);
    final price = (p['price'] is num) ? (p['price'] as num).toDouble() : 0.0;
    final cost = (p['cost'] is num) ? (p['cost'] as num).toDouble() : 0.0;
    final margin = price > 0 ? ((price - cost) / price * 100) : 0.0;

    final imageCard = _imageCard(context, p);
    final descCard = (p['description'] ?? '').toString().isEmpty
        ? null
        : _card(context, title: 'Açıklama', child: Text(p['description'].toString(), style: const TextStyle(height: 1.5)));
    final infoCard = _infoCard(context, 'Bilgiler', [
      ('SKU', p['sku']), ('Barkod', p['barcode']), ('Marka', p['brand']),
      ('Kategori', p['category']), ('Birim', p['unit']),
      ('KDV', p['tax_rate'] == null ? '' : '%${qty(p['tax_rate'])}'),
      ('İskonto', (p['discount_rate'] == null || p['discount_rate'] == 0) ? '' : '%${qty(p['discount_rate'])}'),
    ]);
    final kpi = Row(children: [
      _kpi(context, 'Satış', money(price, currency: (p['currency'] ?? '').toString()), _green),
      const SizedBox(width: 10),
      _kpi(context, 'Alış', money(cost, currency: (p['cost_currency'] ?? '').toString()), Theme.of(context).colorScheme.onSurface),
      const SizedBox(width: 10),
      _kpi(context, 'Kâr marjı', '%${margin.toStringAsFixed(0)}', _amber),
    ]);

    final head = _header(context, p);

    final children = <Widget>[head, const SizedBox(height: 16), kpi, const SizedBox(height: 16)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 320, child: Column(children: [imageCard, if (descCard != null) ...[const SizedBox(height: 16), descCard]])),
        const SizedBox(width: 16),
        Expanded(child: infoCard),
      ]));
    } else {
      children.addAll([imageCard, const SizedBox(height: 16), infoCard]);
      if (descCard != null) children.addAll([const SizedBox(height: 16), descCard]);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: children)))],
    );
  }

  Widget _header(BuildContext context, Map<String, dynamic> p) {
    final scheme = Theme.of(context).colorScheme;
    return Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text((p['name'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        if ((p['sku'] ?? '').toString().isNotEmpty) Text(p['sku'].toString(), style: TextStyle(color: scheme.outline)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          if (p['is_active'] == true) _tag('Aktif', _green),
          if (p['is_featured'] == true) _tag('Öne çıkan', _amber),
          if ((p['category'] ?? '').toString().isNotEmpty) _tag(p['category'].toString(), const Color(0xFF6B7B75)),
        ]),
      ])),
    ]);
  }

  Widget _imageCard(BuildContext context, Map<String, dynamic> p) {
    final scheme = Theme.of(context).colorScheme;
    final url = (p['image_url'] ?? '').toString();
    return _card(context, title: 'Görsel', child: Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 1,
          child: url.isEmpty
              ? Container(color: scheme.surfaceContainerHighest, child: Icon(Icons.inventory_2_outlined, size: 56, color: scheme.outline))
              : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: scheme.surfaceContainerHighest, child: Icon(Icons.broken_image_outlined, size: 48, color: scheme.outline))),
        ),
      ),
      const SizedBox(height: 6),
      TextButton.icon(onPressed: () => _changeImage(context), icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: Text(url.isEmpty ? 'Görsel ekle' : 'Görsel değiştir')),
    ]));
  }

  Widget _kpi(BuildContext context, String l, String v, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.outline, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c, letterSpacing: -.4))),
          ]),
        ),
      );

  Widget _card(BuildContext context, {required String title, required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }

  Widget _infoCard(BuildContext context, String title, List<(String, dynamic)> rows) {
    final scheme = Theme.of(context).colorScheme;
    final visible = rows.where((r) => (r.$2 ?? '').toString().isNotEmpty).toList();
    return _card(context, title: title, child: Column(children: [
      for (final r in visible)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(child: Text(r.$1, style: TextStyle(color: scheme.outline, fontSize: 13))),
            Flexible(child: Text(r.$2.toString(), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
        ),
      if (visible.isEmpty) Text('—', style: TextStyle(color: scheme.outline)),
    ]));
  }

  Widget _tag(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
      );
}
