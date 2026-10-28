import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../logic/category_suggestions.dart';

/// Serbest metin kategori alani + mevcut kategorilerden otomatik tamamlama.
///
/// Kullanici ilk harfleri yazinca [categories] icinden eslesenler alanin
/// altinda listelenir; secilince metin alana yazilir. Listede olmayan yeni bir
/// kategori yine serbestce yazilabilir (secim zorunlu degil). Boylece ayni
/// kategorinin farkli yazimlarla cogalmasi onlenir.
class CategoryField extends StatefulWidget {
  const CategoryField({
    super.key,
    required this.controller,
    required this.categories,
    required this.decoration,
    this.style,
    this.textInputAction,
  });

  /// Formun kendi controller'i; secim de buraya yazilir.
  final TextEditingController controller;

  /// Sirketin mevcut kategorileri (ornegin `/products/facets`).
  final List<String> categories;
  final InputDecoration decoration;
  final TextStyle? style;
  final TextInputAction? textInputAction;

  @override
  State<CategoryField> createState() => _CategoryFieldState();
}

class _CategoryFieldState extends State<CategoryField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Iterable<String> _options(TextEditingValue v) {
    final list = categorySuggestions(widget.categories, v.text);
    // Tek oneri, yazilanin birebir aynisiysa (yalniz buyuk/kucuk harf farki
    // yoksa) listeyi gostermeye gerek yok.
    if (list.length == 1 && list.first == v.text.trim()) return const [];
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      return RawAutocomplete<String>(
        textEditingController: widget.controller,
        focusNode: _focus,
        optionsBuilder: _options,
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
          return TextFormField(
            controller: controller,
            focusNode: focusNode,
            style: widget.style,
            decoration: widget.decoration,
            textInputAction: widget.textInputAction,
            textCapitalization: TextCapitalization.sentences,
            onFieldSubmitted: (_) => onSubmitted(),
          );
        },
        optionsViewBuilder: (context, onSelected, options) => _OptionsList(
            options: options, onSelected: onSelected, width: width),
      );
    });
  }
}

class _OptionsList extends StatelessWidget {
  const _OptionsList(
      {required this.options, required this.onSelected, required this.width});
  final Iterable<String> options;
  final AutocompleteOnSelected<String> onSelected;
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final highlighted = AutocompleteHighlightedOption.of(context);
    final items = options.toList(growable: false);
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Material(
          color: p.surface,
          elevation: 4,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(11),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: width.isFinite ? width : 360, maxHeight: 220),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 4),
              shrinkWrap: true,
              itemCount: items.length,
              itemBuilder: (context, i) {
                final c = items[i];
                final on = i == highlighted;
                return InkWell(
                  onTap: () => onSelected(c),
                  child: Container(
                    color: on ? p.primaryTint : null,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 10),
                    child: Row(children: [
                      Icon(Icons.label_outline, size: 16, color: p.ink3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(c,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: p.onSurface)),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
