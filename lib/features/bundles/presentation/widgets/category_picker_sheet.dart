import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/bundle_pricing.dart';
import '../../data/bundle_repository.dart';

/// Pakete kategori bileseni ("50 Abutment") eklemek icin kategori secer.
/// Donus: secilen kategoriler [categoryProduct] haritasi olarak; iptalde null.
/// [existing]: pakette zaten olan kategori adlari (tekrar secilemez).
Future<List<Map<String, dynamic>>?> showCategoryPicker(BuildContext context,
    {Set<String> existing = const {}}) {
  return showModalBottomSheet<List<Map<String, dynamic>>>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
        heightFactor: .7, child: _CategoryPicker(existing: existing)),
  );
}

class _CategoryPicker extends StatefulWidget {
  const _CategoryPicker({required this.existing});
  final Set<String> existing;

  @override
  State<_CategoryPicker> createState() => _CategoryPickerState();
}

class _CategoryPickerState extends State<_CategoryPicker> {
  final _repo = BundleRepository();
  List<Map<String, dynamic>> _cats = const [];
  final _selected = <String>{};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (_error != null) {
      setState(() {
        _error = null;
        _loading = true;
      });
    }
    _repo.categories().then((c) {
      if (!mounted) return;
      setState(() {
        _cats = c;
        _loading = false;
      });
    }).catchError((Object e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    });
  }

  void _done() => Navigator.pop(context, [
        for (final c in _cats)
          if (_selected.contains('${c['name']}'))
            categoryProduct('${c['name']}', c),
      ]);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: Text('Kategori ekle',
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: p.onSurface)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Text(
          'Müşteri bu miktarı kategorideki ürünlerden teslimatta seçerek alır '
          '(ör. 50 Abutment: 10 tane 3102, 40 tane 3101).',
          style: TextStyle(fontSize: 12, color: p.ink3),
        ),
      ),
      Expanded(child: _body(p)),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _selected.isEmpty ? null : _done,
            child: Text(_selected.isEmpty
                ? 'Kategori seç'
                : '${_selected.length} kategori ekle'),
          ),
        ),
      ),
    ]);
  }

  Widget _body(AppPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return HanioError(message: _error, onRetry: _load);
    }
    if (_cats.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
              'Henüz kategorili ürün yok. Ürün kartında "Kategori" alanını doldurun.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.ink3)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      itemCount: _cats.length,
      separatorBuilder: (_, __) => Divider(height: 1, color: p.line),
      itemBuilder: (_, i) {
        final c = _cats[i];
        final name = '${c['name']}';
        final taken = widget.existing.contains(name);
        final sel = _selected.contains(name);
        final count = (c['product_count'] as num?)?.toInt() ?? 0;
        return CheckboxListTile(
          value: taken || sel,
          onChanged: taken
              ? null
              : (v) => setState(() =>
                  v == true ? _selected.add(name) : _selected.remove(name)),
          activeColor: p.primary,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(name,
              style:
                  TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
          subtitle: Text(
            taken
                ? 'Pakette zaten var'
                // avg_price API'de TRY karsiligidir.
                : '$count ürün · ort. ${money(parseNum(c['avg_price']) ?? 0, currency: 'TRY')} / ${c['unit'] ?? 'adet'}',
            style: TextStyle(fontSize: 12, color: p.ink3),
          ),
        );
      },
    );
  }
}
