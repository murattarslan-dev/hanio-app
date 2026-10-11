import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/barcode_scanner.dart';
import '../../data/bundle_repository.dart';

/// Coklu urun secici (alt panel). Arama ad/SKU/barkod uzerinden sunucuda
/// yapilir; barkod okutulup tek sonuc donerse urun dogrudan secilir.
/// [existingIds] zaten listede olan urunler: "Eklendi" rozetiyle gosterilir
/// ve secilemez. Donus: secilen urunler (secim sirasiyla) ya da null.
Future<List<Map<String, dynamic>>?> showProductPicker(
  BuildContext context, {
  Set<String> existingIds = const {},
  String title = 'Ürün ekle',
}) {
  return showModalBottomSheet<List<Map<String, dynamic>>>(
    context: context,
    // Kok navigator: kabugun alttaki yuzen hub'inin USTUNDE acilsin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
      heightFactor: .88,
      child: _ProductPicker(existingIds: existingIds, title: title),
    ),
  );
}

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({required this.existingIds, required this.title});
  final Set<String> existingIds;
  final String title;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  final _repo = BundleRepository();
  final _q = TextEditingController();
  final _selected = <String, Map<String, dynamic>>{}; // ekleme sirasini korur
  List<Map<String, dynamic>> _results = const [];
  bool _loading = true;
  String? _error;
  Timer? _debounce;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(v.trim()));
  }

  Future<List<Map<String, dynamic>>> _search(String q) async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.searchProducts(q);
      if (!mounted || seq != _seq) return r;
      setState(() {
        _results = r;
        _loading = false;
      });
      return r;
    } catch (e) {
      if (mounted && seq == _seq) {
        setState(() {
          _error = apiErrorMessage(e);
          _loading = false;
        });
      }
      return const [];
    }
  }

  Future<void> _scan() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.isEmpty || !mounted) return;
    _q.text = code;
    final r = await _search(code);
    if (!mounted) return;
    final exact = r.where((e) => (e['barcode'] ?? '').toString() == code).toList();
    final hit = exact.length == 1 ? exact.first : (r.length == 1 ? r.first : null);
    if (hit == null) return;
    final id = '${hit['id']}';
    if (widget.existingIds.contains(id)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${hit['name']} zaten listede')));
      return;
    }
    setState(() => _selected[id] = hit);
  }

  void _toggle(Map<String, dynamic> m) {
    final id = '${m['id']}';
    if (widget.existingIds.contains(id)) return;
    setState(() => _selected.containsKey(id) ? _selected.remove(id) : _selected[id] = m);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(children: [
          Expanded(child: Text(widget.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.onSurface))),
          if (_selected.isNotEmpty)
            TextButton(onPressed: () => setState(_selected.clear), child: const Text('Seçimi temizle')),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: TextField(
          controller: _q,
          autofocus: false,
          onChanged: _onChanged,
          onSubmitted: (v) => _search(v.trim()),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Ürün adı, stok kodu veya barkod',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Barkod okut',
              icon: Icon(Icons.qr_code_scanner, color: p.ink2),
              onPressed: _scan,
            ),
          ),
        ),
      ),
      if (_loading) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
      Expanded(child: _list(p)),
      _footer(p),
    ]);
  }

  Widget _list(AppPalette p) {
    if (_error != null) {
      return Center(child: Text(_error!, style: TextStyle(color: p.danger)));
    }
    if (!_loading && _results.isEmpty) {
      return Center(
        child: Text(_q.text.isEmpty ? 'Henüz ürün yok' : 'Sonuç bulunamadı', style: TextStyle(color: p.ink3)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      itemCount: _results.length,
      separatorBuilder: (_, __) => Divider(height: 1, indent: 64, color: p.line),
      itemBuilder: (_, i) {
        final m = _results[i];
        final id = '${m['id']}';
        final existing = widget.existingIds.contains(id);
        final on = _selected.containsKey(id);
        final sub = [
          if ((m['sku'] ?? '').toString().isNotEmpty) m['sku'].toString(),
          if ((m['brand'] ?? '').toString().isNotEmpty) m['brand'].toString(),
        ].join('  ·  ');
        return ListTile(
          onTap: existing ? null : () => _toggle(m),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          leading: _check(p, on: on || existing, dim: existing),
          title: Text((m['name'] ?? '').toString(),
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: existing ? p.ink3 : p.onSurface)),
          subtitle: sub.isEmpty ? null : Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.ink3)),
          trailing: existing
              ? Text('Eklendi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.ink3))
              : Text(money(m['price'], currency: (m['currency'] ?? '').toString()),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: p.ink2)),
        );
      },
    );
  }

  Widget _check(AppPalette p, {required bool on, required bool dim}) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: on ? (dim ? p.line2 : p.primary) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? (dim ? p.line2 : p.primary) : p.line2, width: 2),
        ),
        child: on ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
      );

  Widget _footer(AppPalette p) {
    final n = _selected.length;
    return Container(
      decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.line))),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(children: [
          Expanded(
            child: Text(
              n == 0 ? 'Eklemek istediğin ürünlere dokun' : '$n ürün seçildi',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: n == 0 ? p.ink3 : p.onSurface),
            ),
          ),
          FilledButton(
            onPressed: n == 0 ? null : () => Navigator.pop(context, _selected.values.toList()),
            child: Text(n == 0 ? 'Ekle' : '$n ürünü ekle'),
          ),
        ]),
      ),
    );
  }
}
