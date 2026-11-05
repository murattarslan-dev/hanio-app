import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/barcode.dart';
import '../../../../core/widgets/barcode_scanner.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/bundle_repository.dart';

/// Urun secici (alt panel). Arama ad/SKU/barkod uzerinden sunucuda, 20'ser
/// sayfali yapilir (asagi kaydirdikca devami yuklenir). Arama bossa en cok
/// satilanlar gelir: [customerId] verilirse once o partnere en cok satilanlar,
/// yoksa genel ([direction]=purchase: tedarikciden en cok alinanlar).
/// Barkod okutulup tek sonuc donerse urun dogrudan secilir.
/// [existingIds] zaten listede olan urunler: "Eklendi" rozetiyle gosterilir
/// ve secilemez. [single]: dokunulan urun hemen secilir (tek elemanli liste).
/// Donus: secilen urunler (secim sirasiyla) ya da null.
Future<List<Map<String, dynamic>>?> showProductPicker(
  BuildContext context, {
  Set<String> existingIds = const {},
  String title = 'Ürün ekle',
  bool single = false,
  String? customerId,
  String direction = 'sale',
}) {
  return showModalBottomSheet<List<Map<String, dynamic>>>(
    context: context,
    // Kok navigator: kabugun alttaki yuzen hub'inin USTUNDE acilsin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    // Coklu secimde surukleyerek kapatma kapali: Navigator.pop'u dogrudan
    // cagirdigi icin secim sorulmadan kaybolurdu. Kapat dugmesi, dis alana
    // dokunma ve geri tusu secim varsa onay ister (PopScope).
    showDragHandle: single,
    enableDrag: single,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
      heightFactor: .88,
      child: _ProductPicker(
        existingIds: existingIds,
        title: title,
        single: single,
        customerId: customerId,
        direction: direction,
      ),
    ),
  );
}

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({
    required this.existingIds,
    required this.title,
    required this.single,
    required this.customerId,
    required this.direction,
  });
  final Set<String> existingIds;
  final String title;
  final bool single;
  final String? customerId;
  final String direction;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  static const _pageSize = 20;

  final _repo = BundleRepository();
  final _q = TextEditingController();
  final _scroll = ScrollController();
  final _selected = <String, Map<String, dynamic>>{}; // ekleme sirasini korur
  List<Map<String, dynamic>> _results = [];
  String _query = '';
  int _page = 0;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  /// Barkod sonucu gibi bilgi mesajlari: SnackBar sheet'in arkasinda kalir,
  /// bu yuzden arama kutusunun altinda gosterilir.
  String? _notice;
  Timer? _debounce;
  int _seq = 0;

  bool get _hasMore => _results.length < _total;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce =
        Timer(const Duration(milliseconds: 300), () => _search(v.trim()));
  }

  void _onScroll() {
    if (_scroll.position.extentAfter < 300) _loadMore();
  }

  Future<({List<Map<String, dynamic>> items, int total})> _fetch(
          String q, int page) =>
      _repo.searchProducts(
        q,
        page: page,
        limit: _pageSize,
        customerId: widget.customerId,
        direction: widget.direction,
      );

  /// Yeni arama: ilk sayfa. Donus: ilk sayfanin kayitlari (barkod eslesmesi icin).
  Future<List<Map<String, dynamic>>> _search(String q) async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
      _notice = null;
    });
    try {
      final r = await _fetch(q, 1);
      if (!mounted || seq != _seq) return r.items;
      setState(() {
        _query = q;
        _results = [...r.items];
        _total = r.total;
        _page = 1;
        _loading = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      return r.items;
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

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final seq = _seq;
    setState(() => _loadingMore = true);
    try {
      final r = await _fetch(_query, _page + 1);
      if (!mounted || seq != _seq) return;
      final have = {for (final m in _results) '${m['id']}'};
      setState(() {
        _results.addAll(r.items.where((m) => !have.contains('${m['id']}')));
        _total = r.total;
        _page += 1;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _scan() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.isEmpty || !mounted) return;
    // GS1 DataMatrix ise metin aramasi da GTIN ile yapilir.
    final term = productBarcodeOf(code);
    _q.text = term;
    // Once birebir barkod eslesmesi (bicim farki yok sayilir), yoksa metin araması.
    var exact = const <Map<String, dynamic>>[];
    try {
      exact = await _repo.productsByBarcode(code);
    } catch (_) {}
    final r = await _search(term);
    if (!mounted) return;
    if (exact.isEmpty) {
      exact = r.where((e) => sameBarcode(e['barcode'], code)).toList();
    }
    final hit =
        exact.length == 1 ? exact.first : (r.length == 1 ? r.first : null);
    if (hit == null) {
      if (exact.isEmpty && r.isEmpty) {
        setState(() => _notice = 'Barkod eşleşmedi: $term');
      }
      return;
    }
    final id = '${hit['id']}';
    if (widget.existingIds.contains(id)) {
      setState(() => _notice = '${hit['name']} zaten listede');
      return;
    }
    if (widget.single) {
      Navigator.pop(context, [hit]);
      return;
    }
    setState(() {
      _selected[id] = hit;
      _notice = '${hit['name']} seçildi';
    });
  }

  /// Kapat / dis alana dokunma / geri: secim varsa onay.
  Future<void> _close() async {
    if (_selected.isNotEmpty &&
        !await confirmAction(context,
            title: 'Seçim kaydedilmedi',
            message:
                '${_selected.length} ürün seçtin. Eklemeden kapatırsan seçim kaybolur.',
            confirmLabel: 'Eklemeden kapat',
            cancelLabel: 'Seçime dön')) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _toggle(Map<String, dynamic> m) {
    final id = '${m['id']}';
    if (widget.existingIds.contains(id)) return;
    if (widget.single) {
      Navigator.pop(context, [m]);
      return;
    }
    setState(() =>
        _selected.containsKey(id) ? _selected.remove(id) : _selected[id] = m);
  }

  /// Arama bossa listenin neye gore siralandigi.
  String? get _sectionLabel {
    if (_query.isNotEmpty) return null;
    if (widget.customerId == null) {
      return widget.direction == 'purchase'
          ? 'En çok alınanlar'
          : 'En çok satılanlar';
    }
    return widget.direction == 'purchase'
        ? 'Bu tedarikçiden en çok alınanlar'
        : 'Bu müşteriye en çok satılanlar';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: _selected.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: _body(p),
    );
  }

  Widget _body(AppPalette p) {
    return Column(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(16, widget.single ? 0 : 8, 8, 10),
        child: Row(children: [
          Expanded(
              child: Text(widget.title,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface))),
          if (_selected.isNotEmpty)
            TextButton(
                onPressed: () => setState(_selected.clear),
                child: const Text('Seçimi temizle')),
          if (!widget.single)
            IconButton(
                tooltip: 'Kapat',
                onPressed: _close,
                icon: Icon(Icons.close, color: p.ink2)),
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
      if (_notice != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            Icon(Icons.info_outline, size: 16, color: p.ink2),
            const SizedBox(width: 6),
            Expanded(
                child: Text(_notice!,
                    style: TextStyle(fontSize: 12.5, color: p.ink2))),
          ]),
        ),
      if (_loading)
        const LinearProgressIndicator(minHeight: 2)
      else
        const SizedBox(height: 2),
      if (_sectionLabel != null && _results.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(children: [
            Icon(Icons.trending_up, size: 15, color: p.ink3),
            const SizedBox(width: 6),
            Text(_sectionLabel!.toUpperCase(),
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5,
                    color: p.ink3)),
          ]),
        ),
      Expanded(child: _list(p)),
      if (!widget.single) _footer(p),
    ]);
  }

  Widget _list(AppPalette p) {
    if (_error != null) {
      return HanioError(
          message: _error, onRetry: () => _search(_q.text.trim()));
    }
    if (!_loading && _results.isEmpty) {
      return Center(
        child: Text(_query.isEmpty ? 'Henüz ürün yok' : 'Sonuç bulunamadı',
            style: TextStyle(color: p.ink3)),
      );
    }
    return ListView.separated(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      itemCount: _results.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, __) =>
          Divider(height: 1, indent: 64, color: p.line),
      itemBuilder: (_, i) {
        if (i == _results.length) {
          // Sayfa sonu: devami yukleniyor (kaydirma tetikler; liste kisa kalirsa buton).
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: _loadingMore
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton(
                      onPressed: _loadMore,
                      child: Text(
                          'Daha fazla göster (${_total - _results.length})')),
            ),
          );
        }
        final m = _results[i];
        final id = '${m['id']}';
        final existing = widget.existingIds.contains(id);
        final on = _selected.containsKey(id);
        final customerSales = (m['customer_sales'] as num?)?.toInt() ?? 0;
        final sub = [
          if ((m['sku'] ?? '').toString().isNotEmpty) m['sku'].toString(),
          if ((m['brand'] ?? '').toString().isNotEmpty) m['brand'].toString(),
        ].join('  ·  ');
        return ListTile(
          onTap: existing ? null : () => _toggle(m),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          leading: widget.single && !existing
              ? Icon(Icons.inventory_2_outlined, color: p.ink3)
              : _check(p, on: on || existing, dim: existing),
          title: Text((m['name'] ?? '').toString(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: existing ? p.ink3 : p.onSurface)),
          subtitle: (sub.isEmpty && customerSales == 0)
              ? null
              : Text(
                  [
                    if (customerSales > 0) '$customerSales kez aldı',
                    if (sub.isNotEmpty) sub,
                  ].join('  ·  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: p.ink3),
                ),
          trailing: existing
              ? Text('Eklendi',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w800, color: p.ink3))
              : Text(
                  money(m['price'], currency: (m['currency'] ?? '').toString()),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: p.ink2)),
        );
      },
    );
  }

  Widget _check(AppPalette p, {required bool on, required bool dim}) =>
      AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: on ? (dim ? p.line2 : p.primary) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: on ? (dim ? p.line2 : p.primary) : p.line2, width: 2),
        ),
        child: on ? Icon(Icons.check, size: 16, color: p.onPrimary) : null,
      );

  Widget _footer(AppPalette p) {
    final n = _selected.length;
    return Container(
      decoration: BoxDecoration(
          color: p.surface, border: Border(top: BorderSide(color: p.line))),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(children: [
          Expanded(
            child: Text(
              n == 0 ? 'Eklemek istediğin ürünlere dokun' : '$n ürün seçildi',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: n == 0 ? p.ink3 : p.onSurface),
            ),
          ),
          FilledButton(
            onPressed: n == 0
                ? null
                : () => Navigator.pop(context, _selected.values.toList()),
            child: Text(n == 0 ? 'Ekle' : '$n ürünü ekle'),
          ),
        ]),
      ),
    );
  }
}
