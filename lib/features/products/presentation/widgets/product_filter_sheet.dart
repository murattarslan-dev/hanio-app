import 'package:flutter/material.dart';

import '../../logic/product_list_cubit.dart';

/// Ürün katalog filtresi. Uygulanırsa yeni ProductFilter döner, iptalde null.
Future<ProductFilter?> showProductFilter(
  BuildContext context, {
  required ProductFilter current,
  required List<String> categories,
  required List<String> brands,
}) {
  return showModalBottomSheet<ProductFilter>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ProductFilterSheet(
        current: current, categories: categories, brands: brands),
  );
}

class _ProductFilterSheet extends StatefulWidget {
  const _ProductFilterSheet(
      {required this.current, required this.categories, required this.brands});
  final ProductFilter current;
  final List<String> categories;
  final List<String> brands;

  @override
  State<_ProductFilterSheet> createState() => _ProductFilterSheetState();
}

class _ProductFilterSheetState extends State<_ProductFilterSheet> {
  String? _category;
  String? _brand;
  late final TextEditingController _min;
  late final TextEditingController _max;

  @override
  void initState() {
    super.initState();
    _category = widget.current.category;
    _brand = widget.current.brand;
    _min = TextEditingController(
        text: widget.current.priceMin?.toStringAsFixed(0) ?? '');
    _max = TextEditingController(
        text: widget.current.priceMax?.toStringAsFixed(0) ?? '');
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  double? _d(String s) =>
      s.trim().isEmpty ? null : double.tryParse(s.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 4,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Text('Filtrele', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.pop(context, const ProductFilter()),
                child: const Text('Temizle'),
              ),
            ]),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(
                  labelText: 'Kategori', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: null, child: Text('Tümü')),
                for (final c in widget.categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _brand,
              isExpanded: true,
              decoration: const InputDecoration(
                  labelText: 'Marka', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: null, child: Text('Tümü')),
                for (final b in widget.brands)
                  DropdownMenuItem(value: b, child: Text(b)),
              ],
              onChanged: (v) => setState(() => _brand = v),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _min,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Min fiyat', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _max,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Max fiyat', border: OutlineInputBorder()),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                ProductFilter(
                  q: widget.current.q,
                  category: _category,
                  brand: _brand,
                  priceMin: _d(_min.text),
                  priceMax: _d(_max.text),
                ),
              ),
              child: const Text('Uygula'),
            ),
          ]),
    );
  }
}
