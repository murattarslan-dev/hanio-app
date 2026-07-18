import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/utils/format.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/product_repository.dart';
import '../logic/product_detail_cubit.dart';

class ProductDetailPage extends StatelessWidget {
  const ProductDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductDetailCubit(ProductRepository(), id),
      child: _DetailView(id: id),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

  Future<void> _changeImage(BuildContext context) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null || !context.mounted) return;
    final err = await context.read<ProductDetailCubit>().setImage(file);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _edit(BuildContext context, Map<String, dynamic> product) async {
    final cfg = moduleByKey('products')!;
    final repo = ProductRepository();
    await openCrudForm(
      context,
      config: cfg,
      initial: product,
      onSave: (b) async {
        try {
          await repo.update(id, b);
          return null;
        } catch (e) {
          return apiErrorMessage(e);
        }
      },
    );
    if (context.mounted) context.read<ProductDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu urun kalici olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
        return Scaffold(
          appBar: AppBar(
            title: const Text('Urun'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/products')),
            actions: loaded
                ? [
                    IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(context, state.product)),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
                  ]
                : null,
          ),
          body: switch (state.status) {
            ProductDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            ProductDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            ProductDetailStatus.loaded => _body(context, state.product),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> p) {
    final scheme = Theme.of(context).colorScheme;
    final imageUrl = (p['image_url'] ?? '').toString();

    Widget infoRow(String label, dynamic value) {
      if ((value ?? '').toString().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: scheme.outline))),
          Expanded(child: Text(value.toString())),
        ]),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: imageUrl.isEmpty
                  ? Container(
                      width: 160,
                      height: 160,
                      color: scheme.surfaceContainerHighest,
                      child: const Icon(Icons.inventory_2_outlined, size: 48))
                  : Image.network(imageUrl, width: 160, height: 160, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                          width: 160,
                          height: 160,
                          color: scheme.surfaceContainerHighest,
                          child: const Icon(Icons.broken_image_outlined, size: 40))),
            ),
            TextButton.icon(
                onPressed: () => _changeImage(context),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Gorsel degistir')),
          ]),
        ),
        const SizedBox(height: 8),
        Text((p['name'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          if (p['is_active'] == true) const Chip(label: Text('Aktif')),
          if (p['is_featured'] == true) const Chip(label: Text('One cikan')),
        ]),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.outlineVariant)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Satis', style: TextStyle(color: scheme.outline)),
                  Text(money(p['price'], currency: (p['currency'] ?? '').toString()),
                      style: Theme.of(context).textTheme.titleLarge),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Alis', style: TextStyle(color: scheme.outline)),
                  Text(money(p['cost'], currency: (p['cost_currency'] ?? '').toString()),
                      style: Theme.of(context).textTheme.titleLarge),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        infoRow('SKU', p['sku']),
        infoRow('Barkod', p['barcode']),
        infoRow('Marka', p['brand']),
        infoRow('Kategori', p['category']),
        infoRow('Birim', p['unit']),
        infoRow('KDV (%)', p['tax_rate']),
        if ((p['description'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(p['description'].toString()),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}
