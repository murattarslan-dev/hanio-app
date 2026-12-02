import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/form_values.dart';
import '../../../../core/utils/format.dart';
import '../../logic/product_list_cubit.dart';
import '../../../../l10n/l10n.dart';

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
  String? _rangeError;

  @override
  void initState() {
    super.initState();
    _category = widget.current.category;
    _brand = widget.current.brand;
    _min = TextEditingController(
        text: widget.current.priceMin == null
            ? ''
            : numToInput(widget.current.priceMin));
    _max = TextEditingController(
        text: widget.current.priceMax == null
            ? ''
            : numToInput(widget.current.priceMax));
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  double? _d(String s) => s.trim().isEmpty ? null : parseNum(s.trim());

  void _apply() {
    final err = amountText(_min.text) ??
        amountText(_max.text) ??
        rangeText(_min.text, _max.text);
    if (err != null) {
      setState(() => _rangeError = err);
      return;
    }
    Navigator.pop(
      context,
      ProductFilter(
        q: widget.current.q,
        category: _category,
        brand: _brand,
        priceMin: _d(_min.text),
        priceMax: _d(_max.text),
        lowStock: widget.current.lowStock,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Kucuk ekranda ve klavye acikken kaydirilabilir.
    return SingleChildScrollView(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 4,
          bottom: MediaQuery.of(context).viewInsets.bottom +
              MediaQuery.viewPaddingOf(context).bottom +
              16),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Text(context.l10n.productsFilterButton,
                  style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              TextButton(
                // Arama metni korunur; yalniz filtreler temizlenir.
                onPressed: () =>
                    Navigator.pop(context, ProductFilter(q: widget.current.q)),
                child: Text(context.l10n.productsFilterClear),
              ),
            ]),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: context.l10n.productsFieldCategory,
                  border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem(
                    value: null, child: Text(context.l10n.productsFilterAll)),
                for (final c in widget.categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _brand,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: context.l10n.productsFieldBrand,
                  border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem(
                    value: null, child: Text(context.l10n.productsFilterAll)),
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
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    if (_rangeError != null) setState(() => _rangeError = null);
                  },
                  decoration: InputDecoration(
                      labelText: context.l10n.productsFilterMinPrice,
                      errorText: _rangeError,
                      border: const OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _max,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _apply(),
                  onChanged: (_) {
                    if (_rangeError != null) setState(() => _rangeError = null);
                  },
                  decoration: InputDecoration(
                      labelText: context.l10n.productsFilterMaxPrice,
                      errorText: _rangeError == null ? null : '',
                      border: const OutlineInputBorder()),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(context.l10n.productsFilterPriceNote,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _apply,
              child: Text(context.l10n.productsFilterApply),
            ),
          ]),
    );
  }
}
