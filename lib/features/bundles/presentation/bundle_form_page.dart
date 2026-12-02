import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../../core/widgets/vat_mode.dart';
import '../../../core/utils/format.dart';
import '../bundles_module.dart';
import '../data/bundle_pricing.dart';
import '../data/bundle_repository.dart';
import 'widgets/bundle_ui.dart';
import '../../../l10n/l10n.dart';

enum _PriceMode { amount, percent }

class BundleFormPage extends StatefulWidget {
  const BundleFormPage({super.key, this.id});
  final String? id;

  @override
  State<BundleFormPage> createState() => _BundleFormPageState();
}

class _BundleFormPageState extends State<BundleFormPage> {
  final _repo = BundleRepository();
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _desc = TextEditingController();
  final _priceC = TextEditingController();
  final _pctC = TextEditingController();

  final _lines = <BundleLine>[];
  FxTable _fx = const FxTable.empty();
  String _currency = 'TRY';
  _PriceMode _mode = _PriceMode.amount;
  VatMode _vat =
      VatMode.excl; // tutar girisi KDV dahil mi (kayit her zaman haric)
  bool _isActive = true;
  bool _loading = true, _saving = false;
  bool _showLineError = false;

  /// Duzenlenecek paket yuklenemediyse: form ACILMAZ (bos formu kaydetmek
  /// paketi ezer), "Tekrar dene" gosterilir.
  String? _loadError;

  /// Kaydedilmemis degisiklik (yukleme sirasinda doldurulanlar sayilmaz).
  bool _dirty = false;
  bool _submitted = false;

  bool get _isEdit => widget.id != null;

  void _touch() {
    if (_loading || _dirty || !mounted) return;
    setState(() => _dirty = true);
  }

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _code, _desc, _priceC, _pctC]) {
      c.addListener(_touch);
    }
    _load();
  }

  /// Kur tablosu ve paket ayri istenir: kur alinamazsa (rates() hatali tablo
  /// doner, uyari + "Tekrar dene") paket yine acilir; paket alinamazsa form
  /// acilmaz.
  Future<void> _load() async {
    if (_loadError != null) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    final fxFuture = _repo.rates();
    Map<String, dynamic>? b;
    if (_isEdit) {
      try {
        b = await _repo.detail(widget.id!);
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _loadError = apiErrorMessage(e);
        });
        return;
      }
    }
    final fx = await fxFuture;
    if (!mounted) return;
    setState(() {
      _fx = fx;
      if (b != null) {
        _name.text = (b['name'] ?? '').toString();
        _code.text = (b['code'] ?? '').toString();
        _desc.text = (b['description'] ?? '').toString();
        _currency = (b['currency'] ?? 'TRY').toString();
        _isActive = b['is_active'] != false;
        _priceC.text = numToInput(b['price']);
        _lines
          ..clear()
          ..addAll(bundleLinesOf(b));
      }
      _loading = false;
    });
  }

  /// Kur tablosunu yeniden ister (kur hatasi uyarisindaki "Tekrar dene").
  Future<void> _reloadRates() async {
    final fx = await _repo.rates();
    if (mounted) setState(() => _fx = fx);
  }

  /// setState + kirli isareti (secim/bilesen degisiklikleri).
  void _change(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
      });

  @override
  void dispose() {
    for (final c in [_name, _code, _desc, _priceC, _pctC]) {
      c.dispose();
    }
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ---------- hesap ----------

  double _num(TextEditingController c) =>
      double.tryParse(unformatInput(c.text)) ?? 0;
  double get _listTotal => bundleListTotal(_lines, _currency, _fx);

  /// Bilesenlerin agirlikli KDV orani (KDV dahil girisi hariçe cevirmek icin).
  double get _vatRate => bundleVatRate(_lines, _currency, _fx);

  /// Paket fiyati (KDV haric). Tutar bos birakilirsa liste toplami kullanilir.
  /// KDV dahil girildiyse efektif oranla hariçe cevrilir.
  double get _price {
    if (_mode == _PriceMode.percent) {
      return _listTotal * (1 - _num(_pctC) / 100);
    }
    if (_priceC.text.trim().isEmpty) return _listTotal;
    return _vat == VatMode.incl
        ? vatExclusive(_num(_priceC), _vatRate)
        : _num(_priceC);
  }

  /// KDV modunu degistir: yazili tutar ayni paket fiyatini gosterecek sekilde cevrilir.
  void _setVat(VatMode m) {
    if (m == _vat) return;
    _change(() {
      if (_priceC.text.trim().isNotEmpty) {
        final v = _num(_priceC);
        _priceC.text = numToInput(m == VatMode.incl
            ? vatInclusive(v, _vatRate)
            : _round2(vatExclusive(v, _vatRate)));
      }
      _vat = m;
    });
  }

  double _round2(double v) => (v * 100).roundToDouble() / 100;

  /// Oran etiketi: tum bilesenler ayni orandaysa "%20", degilse "ort. %18,3".
  String get _vatRateLabel {
    final rates = {for (final l in _lines) l.taxRate};
    return rates.length <= 1
        ? '%${qty(_vatRate)}'
        : context.l10n.bundlesFormVatRateAvg(pctLabel(_vatRate));
  }

  void _setMode(_PriceMode m) {
    if (m == _mode) return;
    final price = _price;
    _change(() {
      if (m == _PriceMode.percent) {
        _pctC.text =
            _listTotal > 0 ? pctLabel(bundleSavingPct(_listTotal, price)) : '';
      } else {
        _priceC.text = numToInput(_vat == VatMode.incl
            ? vatInclusive(price, _vatRate)
            : _round2(price));
      }
      _mode = m;
    });
  }

  /// Hizli indirim: yuzde moduna gecip degeri yazar.
  void _quickPct(double pct) => _change(() {
        _mode = _PriceMode.percent;
        _pctC.text = qty(pct);
      });

  void _useListPrice() => _change(() {
        _mode = _PriceMode.amount;
        _priceC.clear();
      });

  void _setCurrency(String cur) {
    if (cur == _currency) return;
    _change(() {
      // Elle yazilmis tutari yeni birime cevir (kur varsa); yuzde modunda gerek yok.
      if (_mode == _PriceMode.amount &&
          _priceC.text.trim().isNotEmpty &&
          _fx.canConvert(_currency, cur)) {
        _priceC.text =
            numToInput(_round2(_fx.convert(_num(_priceC), _currency, cur)));
      }
      _currency = cur;
    });
  }

  /// Paket para birimine cevrilemeyen (kuru olmayan) urun para birimleri.
  Set<String> get _missingRates => {
        for (final l in _lines)
          if (l.currency.toUpperCase() != _currency.toUpperCase() &&
              !_fx.canConvert(l.currency, _currency))
            l.currency.toUpperCase(),
      };

  // ---------- bilesenler ----------

  Future<void> _addProducts() async {
    final picked = await showProductPicker(context,
        existingIds: {for (final l in _lines) l.productId});
    if (picked == null || picked.isEmpty || !mounted) return;
    _change(() {
      _lines.addAll(picked.map((m) => BundleLine(m, 1)));
      _showLineError = false;
    });
  }

  /// Kategori bileseni: musteri miktari kategorideki urunlerden teslimatta secer.
  Future<void> _addCategories() async {
    final picked = await showCategoryPicker(context, existing: {
      for (final l in _lines)
        if (l.category != null) l.category!,
    });
    if (picked == null || picked.isEmpty || !mounted) return;
    _change(() {
      _lines.addAll(picked.map((m) => BundleLine(m, 1)));
      _showLineError = false;
    });
  }

  /// Paketteki pasif urunler: varken paket aktif olamaz.
  List<String> get _passiveNames => [
        for (final l in _lines)
          if (l.isPassive) l.name,
      ];

  void _setQty(BundleLine l, double v) =>
      _change(() => l.quantity = v < 0 ? 0 : v);

  /// Bileseni cikarir; "Geri al" ile ayni yerine geri konur.
  void _remove(BundleLine l) {
    final i = _lines.indexOf(l);
    if (i < 0) return;
    _change(() => _lines.removeAt(i));
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      content: Text(context.l10n.bundlesFormLineRemoved(l.name)),
      action: SnackBarAction(
        label: context.l10n.commonUndo,
        onPressed: () {
          if (!mounted || _lines.contains(l)) return;
          _change(() => _lines.insert(i.clamp(0, _lines.length), l));
        },
      ),
    ));
  }

  Future<void> _editQty(BundleLine l) async {
    final cur = qty(l.quantity);
    // Mevcut deger secili gelsin: yazilan sayi eskisinin yerine gecer.
    final c = TextEditingController(text: cur)
      ..selection = TextSelection(baseOffset: 0, extentOffset: cur.length);
    String? error;
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        void submit() {
          final n = parseNum(c.text);
          if (n == null || n <= 0) {
            setD(() => error = context.l10n.bundlesFormQtyPositive);
            return;
          }
          Navigator.pop(ctx, n);
        }

        return AlertDialog(
          title: Text(l.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
            ],
            onChanged: (_) {
              if (error != null) setD(() => error = null);
            },
            decoration: InputDecoration(
                labelText: context.l10n.bundlesFormQty,
                suffixText: l.unit,
                errorText: error),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(context.l10n.commonCancelForm)),
            FilledButton(
                onPressed: submit, child: Text(context.l10n.bundlesFormQtyOk)),
          ],
        );
      }),
    );
    c.dispose();
    if (v != null && v > 0) _setQty(l, v);
  }

  /// Dogrulama basarisizsa ilk hatali alana kaydirir.
  void _scrollToFirstError() {
    Element? first;
    void visit(Element e) {
      if (first != null) return;
      if (e is StatefulElement &&
          e.state is FormFieldState &&
          (e.state as FormFieldState).hasError) {
        first = e;
        return;
      }
      e.visitChildren(visit);
    }

    _formKey.currentContext?.visitChildElements(visit);
    final target = first ?? _linesKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target,
          alignment: 0.2, duration: const Duration(milliseconds: 250));
    }
  }

  final _linesKey = GlobalKey();

  // ---------- kaydet ----------

  Future<void> _save() async {
    if (_saving) return;
    final formOk = _formKey.currentState!.validate();
    final linesOk = _lines.isNotEmpty && _lines.every((l) => l.quantity > 0);
    setState(() {
      _showLineError = !linesOk;
      _submitted = true;
    });
    if (!formOk || !linesOk) {
      _scrollToFirstError();
      return;
    }
    final price = _round2(_price);
    if (price < 0) {
      _snack(context.l10n.bundlesFormNegativePrice);
      return;
    }
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'code': _code.text.trim(),
      'description': _desc.text.trim(),
      'price': price,
      'currency': _currency,
      // Pasif urun iceren paket aktif kaydedilemez (sunucu da reddeder).
      'is_active': _isActive && _passiveNames.isEmpty,
      'items': [
        for (final l in _lines)
          l.category != null
              ? {'category': l.category, 'quantity': l.quantity}
              : {'product_id': l.productId, 'quantity': l.quantity},
      ],
    };
    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await _repo.update(widget.id!, body);
        if (!mounted) return;
        _snack(context.l10n.bundlesFormUpdatedSnack);
        setState(() => _dirty = false);
        context.goBundleDetail(widget.id!);
      } else {
        final created = await _repo.create(body);
        if (!mounted) return;
        _snack(context.l10n.bundlesFormCreatedSnack);
        setState(() => _dirty = false);
        context.goBundleDetail('${created['id']}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(apiErrorMessage(e));
    }
  }

  void _goBack() =>
      _isEdit ? context.goBundleDetail(widget.id!) : context.goBundles();

  /// "Vazgeç": kirliyse onay (bu context guard'in ustunde; onay burada).
  Future<void> _close() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    setState(() => _dirty = false);
    await UnsavedChangesGuard.leave(context, force: true, fallback: _goBack);
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      final err = HanioError(message: _loadError, onRetry: _load);
      return isWide(context) ? err : Scaffold(body: err);
    }
    return UnsavedChangesGuard(dirty: _dirty, child: _page(p));
  }

  AutovalidateMode get _autovalidate => _submitted
      ? AutovalidateMode.onUserInteraction
      : AutovalidateMode.disabled;

  Widget _page(AppPalette p) {
    final title = _isEdit
        ? context.l10n.bundlesEditBundle
        : context.l10n.bundlesNewButton;
    if (isWide(context)) {
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
              color: p.surface,
              border: Border(bottom: BorderSide(color: p.line))),
          child: Row(children: [
            IconButton(
                tooltip: context.l10n.bundlesFormBack,
                icon: Icon(Icons.arrow_back, color: p.onSurface),
                onPressed: _close),
            const SizedBox(width: 4),
            Text(title, style: context.type.kpi),
          ]),
        ),
        Expanded(
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidate,
            child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(children: [
                                _infoSection(),
                                const SizedBox(height: 14),
                                _linesSection()
                              ]),
                            ),
                            const SizedBox(width: 16),
                            SizedBox(
                              width: 360,
                              child: Column(children: [
                                _priceSection(),
                                const SizedBox(height: 14),
                                _statusBox()
                              ]),
                            ),
                          ]),
                    ),
                  ),
                ]),
          ),
        ),
        _footer(),
      ]);
    }
    // Mobil: Kaydet/Vazgec ve paket fiyati altta sabit.
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidate,
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _infoSection(),
                  const SizedBox(height: 14),
                  _linesSection(),
                  const SizedBox(height: 14),
                  _priceSection(),
                  const SizedBox(height: 14),
                  _statusBox(),
                ]),
          ),
        ),
        _footer(),
      ]),
    );
  }

  Widget _section(
      {Key? key,
      required IconData icon,
      required String title,
      Widget? trailing,
      bool wrapTrailing = false,
      required Widget child}) {
    final p = context.palette;
    final head = Row(children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
            color: p.primaryTint, borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 16, color: p.primaryInk),
      ),
      const SizedBox(width: 9),
      Expanded(child: Text(title, style: context.type.button)),
      if (trailing != null && !wrapTrailing) trailing,
    ]);
    return Container(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Genis eylemler (iki dugme) dar ekranda basligi sikistirmasin:
        // baslik altinda saga yasli satira kayar.
        if (trailing != null && wrapTrailing)
          LayoutBuilder(builder: (context, c) {
            if (c.maxWidth >= 420) {
              return Row(children: [Expanded(child: head), trailing]);
            }
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  head,
                  Align(alignment: Alignment.centerRight, child: trailing),
                ]);
          })
        else
          head,
        const SizedBox(height: 14),
        child,
      ]),
    );
  }

  Widget _infoSection() => _section(
        icon: Icons.inventory_2_outlined,
        title: context.l10n.bundlesFormInfoSection,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _labeled(
              context.l10n.bundlesFormName,
              _input(_name,
                  hint: context.l10n.bundlesFormNameHint, required: true)),
          const SizedBox(height: 12),
          _labeled(context.l10n.bundlesFormCode,
              _input(_code, hint: context.l10n.bundlesFormCodeHint)),
          const SizedBox(height: 12),
          _labeled(
              context.l10n.bundlesDescription,
              _input(_desc,
                  hint: context.l10n.bundlesFormDescriptionHint, lines: 2)),
        ]),
      );

  Widget _linesSection() {
    final p = context.palette;
    final missing = _missingRates;
    return _section(
      key: _linesKey,
      icon: Icons.list_alt_outlined,
      title: _lines.isEmpty
          ? context.l10n.bundlesContents
          : context.l10n.bundlesFormContentsCount(_lines.length),
      wrapTrailing: true,
      trailing: _lines.isEmpty
          ? null
          : Wrap(alignment: WrapAlignment.end, children: [
              TextButton.icon(
                  onPressed: _addCategories,
                  icon: const Icon(Icons.category_outlined, size: 18),
                  label: Text(context.l10n.bundlesCategoryBadge)),
              TextButton.icon(
                  onPressed: _addProducts,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(context.l10n.bundlesFormAddProductShort)),
            ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_lines.isEmpty) ...[
          _emptyLines(p),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _addCategories,
            icon: const Icon(Icons.category_outlined, size: 18),
            label: Text(context.l10n.bundlesFormAddCategory),
          ),
        ] else
          for (var i = 0; i < _lines.length; i++)
            _lineRow(p, _lines[i], last: i == _lines.length - 1),
        if (_showLineError) ...[
          const SizedBox(height: 8),
          Text(context.l10n.bundlesFormLinesRequired,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w600, color: p.danger)),
        ],
        if (missing.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            _fx.error != null
                ? context.l10n
                    .bundlesFormFxFailed('${_fx.error}', missing.join(', '))
                : context.l10n.bundlesFormFxMissing(missing.join(', ')),
            style: context.type.caption.copyWith(color: p.danger),
          ),
          if (_fx.error != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  onPressed: _reloadRates,
                  child: Text(context.l10n.commonRetry)),
            ),
        ],
      ]),
    );
  }

  Widget _emptyLines(AppPalette p) => InkWell(
        onTap: _addProducts,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            color: p.surfaceAlt,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
                color: _showLineError ? p.danger : p.line2, width: 1.5),
          ),
          child: Column(children: [
            Icon(Icons.add_shopping_cart_outlined,
                size: 28, color: _showLineError ? p.danger : p.primary),
            const SizedBox(height: 8),
            Text(context.l10n.bundlesPickerTitle,
                style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(context.l10n.bundlesFormEmptyLinesHint,
                textAlign: TextAlign.center, style: context.type.caption),
          ]),
        ),
      );

  Widget _lineRow(AppPalette p, BundleLine l, {required bool last}) {
    final unit = l.unitIn(_currency, _fx);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: last
          ? null
          : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (l.category != null) ...[
                const CategoryBadge(),
                const SizedBox(width: 6)
              ],
              if (l.isPassive) ...[
                CategoryBadge(
                    label: context.l10n.bundlesStatusPassive, muted: true),
                const SizedBox(width: 6)
              ],
              Flexible(
                child: Text(l.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w700, color: p.onSurface)),
              ),
            ]),
            const SizedBox(height: 2),
            Text(
              l.category != null
                  ? context.l10n.bundlesFormCategoryLine(
                      money(unit, currency: _currency),
                      l.unit,
                      '${l.product['product_count'] ?? 0}')
                  : '${money(unit, currency: _currency)} / ${l.unit}',
              style: context.type.caption,
            ),
          ]),
        ),
        const SizedBox(width: 8),
        _stepper(p, l),
        IconButton(
          tooltip: context.l10n.bundlesFormRemoveLine,
          icon: Icon(Icons.close, size: 18, color: p.ink3),
          onPressed: () => _remove(l),
        ),
      ]),
    );
  }

  Widget _stepper(AppPalette p, BundleLine l) {
    Widget btn(IconData ic, String tip, VoidCallback? on) => Tooltip(
          message: tip,
          child: InkWell(
            onTap: on,
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
                width: 44,
                height: 44,
                child:
                    Icon(ic, size: 18, color: on == null ? p.line2 : p.ink2)),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line2),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(Icons.remove, context.l10n.bundlesFormDecrease,
            l.quantity > 1 ? () => _setQty(l, l.quantity - 1) : null),
        InkWell(
          onTap: () => _editQty(l),
          // Ekran okuyucu: miktara dokununca elle yazma diyalogu acilir.
          child: Container(
            constraints: const BoxConstraints(minWidth: 34),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(qty(l.quantity),
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
          ),
        ),
        btn(Icons.add, context.l10n.bundlesFormIncrease,
            () => _setQty(l, l.quantity + 1)),
      ]),
    );
  }

  Widget _priceSection() {
    final p = context.palette;
    final list = _listTotal;
    final price = _price;
    final diff = list - price;
    final usingList = _mode == _PriceMode.amount && _priceC.text.trim().isEmpty;
    return _section(
      icon: Icons.local_offer_outlined,
      title: context.l10n.bundlesPrice,
      trailing: Text(context.l10n.bundlesVatExcluded,
          style: context.type.caption.copyWith(fontWeight: FontWeight.w700)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SegmentedButton<_PriceMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
                value: _PriceMode.amount,
                label: Text(context.l10n.bundlesFormModeAmount)),
            ButtonSegment(
                value: _PriceMode.percent,
                label: Text(context.l10n.bundlesFormModePercent)),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => _setMode(s.first),
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _mode == _PriceMode.amount
                ? TextFormField(
                    controller: _priceC,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [ThousandsInputFormatter()],
                    onChanged: (_) => setState(() {}),
                    style: context.type.title
                        .copyWith(fontWeight: FontWeight.w700),
                    decoration: _dec(list > 0
                        ? money(list, currency: _currency)
                        : context.l10n.bundlesFormPriceHint(_currency)),
                  )
                : TextFormField(
                    controller: _pctC,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9,]'))
                    ],
                    onChanged: (_) => setState(() {}),
                    style: context.type.title
                        .copyWith(fontWeight: FontWeight.w700),
                    decoration: _dec('0').copyWith(prefixText: '% '),
                    validator: (v) => percentText(v),
                  ),
          ),
          const SizedBox(width: 8),
          _currencySel(),
        ]),
        if (_mode == _PriceMode.amount) ...[
          const SizedBox(height: 10),
          Row(children: [
            VatModeToggle(mode: _vat, onChanged: _setVat),
          ]),
          if (_priceC.text.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            VatHint(
              mode: _vat,
              amount: _num(_priceC),
              ratePct: _vatRate,
              currency: _currency,
              rateLabel: _vatRateLabel,
            ),
          ],
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final v in const [5.0, 10.0, 15.0, 20.0])
            _quickChip(p, '%${qty(v)}', () => _quickPct(v),
                selected: _mode == _PriceMode.percent && _num(_pctC) == v),
          _quickChip(p, context.l10n.bundlesFormListPrice, _useListPrice,
              selected: usingList),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: p.surfaceAlt, borderRadius: BorderRadius.circular(13)),
          child: Column(children: [
            _sumRow(p, context.l10n.bundlesListTotal,
                money(list, currency: _currency)),
            const SizedBox(height: 6),
            _sumRow(
              p,
              diff >= 0
                  ? context.l10n.bundlesDiscount
                  : context.l10n.bundlesOverListDiff,
              diff.abs() < 0.005
                  ? '—'
                  : '${diff > 0 ? '−' : '+'}${money(diff.abs(), currency: _currency)}',
              color: diff > 0.005
                  ? p.primaryInk
                  : (diff < -0.005 ? p.danger : null),
            ),
            Divider(height: 18, color: p.line2),
            Row(children: [
              Expanded(
                  child: Text(context.l10n.bundlesPrice,
                      style: context.type.body
                          .copyWith(fontWeight: FontWeight.w800))),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(money(price, currency: _currency),
                    style: context.type.subtitle.copyWith(letterSpacing: -.3)),
                const SizedBox(height: 3),
                SavingBadge(pct: bundleSavingPct(list, price)),
              ]),
            ]),
            const SizedBox(height: 6),
            _sumRow(p, context.l10n.bundlesFormVatIncluded(_vatRateLabel),
                money(vatInclusive(price, _vatRate), currency: _currency)),
            if (usingList && _lines.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(context.l10n.bundlesFormEmptyPriceNote,
                  style: context.type.caption),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _sumRow(AppPalette p, String label, String value, {Color? color}) =>
      Row(children: [
        Expanded(child: Text(label, style: context.type.bodySm)),
        Text(value,
            style: context.type.bodySm.copyWith(
                fontWeight: FontWeight.w700, color: color ?? p.onSurface)),
      ]);

  Widget _quickChip(AppPalette p, String label, VoidCallback onTap,
          {bool selected = false}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? p.primaryTint : p.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? p.primary : p.line2),
          ),
          child: Text(label,
              style: context.type.caption.copyWith(
                  fontWeight: FontWeight.w800,
                  color: selected ? p.primaryInk : p.ink2)),
        ),
      );

  Widget _statusBox() {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: p.line2)),
      child: Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            activeThumbColor: p.primary,
            title: Text(context.l10n.bundlesStatusActive,
                style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text(
              _passiveNames.isEmpty
                  ? context.l10n.bundlesFormActiveHint
                  : context.l10n
                      .bundlesFormPassiveProducts(_passiveNames.join(', ')),
              style: context.type.caption
                  .copyWith(color: _passiveNames.isEmpty ? p.ink3 : p.danger),
            ),
            value: _isActive && _passiveNames.isEmpty,
            onChanged: _passiveNames.isEmpty
                ? (v) => _change(() => _isActive = v)
                : null,
          )),
    );
  }

  // ---------- form parçaları (ürün formuyla aynı görünüm) ----------

  Widget _labeled(String label, Widget field) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: context.type.label),
      const SizedBox(height: 6),
      field,
    ]);
  }

  InputDecoration _dec(String? hint) {
    final p = context.palette;
    OutlineInputBorder b(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(color: c));
    return InputDecoration(
      hintText: hint,
      hintStyle: context.type.body.copyWith(color: p.ink3),
      filled: true,
      fillColor: p.surfaceAlt,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      enabledBorder: b(p.line2),
      border: b(p.line2),
      focusedBorder: b(p.primary),
      errorBorder: b(p.danger),
      focusedErrorBorder: b(p.danger),
    );
  }

  Widget _input(TextEditingController c,
      {String? hint, bool required = false, int lines = 1}) {
    return TextFormField(
      controller: c,
      maxLines: lines,
      keyboardType: lines > 1 ? TextInputType.multiline : null,
      textInputAction:
          lines > 1 ? TextInputAction.newline : TextInputAction.next,
      style: context.type.body,
      decoration: _dec(hint),
      validator: (v) => required ? requiredText(v) : null,
    );
  }

  Widget _currencySel() {
    final p = context.palette;
    return SizedBox(
      width: 92,
      child: DropdownButtonFormField<String>(
        initialValue: _currency,
        isDense: true,
        style: context.type.body,
        dropdownColor: p.surface,
        icon: Icon(Icons.expand_more, size: 18, color: p.ink3),
        decoration: _dec(null),
        items: const [
          DropdownMenuItem(value: 'TRY', child: Text('TRY')),
          DropdownMenuItem(value: 'USD', child: Text('USD')),
          DropdownMenuItem(value: 'EUR', child: Text('EUR')),
        ],
        onChanged: (v) => _setCurrency(v ?? 'TRY'),
      ),
    );
  }

  /// Kaydet/Vazgec seridi (mobilde paket fiyatiyla).
  Widget _footer() {
    final wide = isWide(context);
    final cancel = HanioButton(context.l10n.commonCancelForm,
        tone: HanioTone.neutral,
        expand: !wide,
        onPressed: _saving ? null : _close);
    final save = HanioButton(context.l10n.commonSave,
        expand: !wide, loading: _saving, onPressed: _save);
    if (wide) {
      return HanioBottomBar(
          child: Row(children: [cancel, const Spacer(), save]));
    }
    return HanioBottomBar(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_lines.isNotEmpty) ...[
          Row(children: [
            Text(context.l10n.bundlesFormFooterPrice,
                style:
                    context.type.label.copyWith(fontWeight: FontWeight.w400)),
            const Spacer(),
            Text(money(_price, currency: _currency), style: context.type.title),
          ]),
          const SizedBox(height: 8),
        ],
        Row(children: [
          Expanded(child: cancel),
          const SizedBox(width: 10),
          Expanded(child: save),
        ]),
      ]),
    );
  }
}
