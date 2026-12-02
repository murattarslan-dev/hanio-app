import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../../core/widgets/vat_mode.dart';
import '../data/product_repository.dart';
import '../logic/price_tiers.dart';
import '../products_module.dart';
import '../../../core/widgets/category_field.dart';
import '../../../l10n/l10n.dart';

/// Kademeli fiyat formundaki bir satir (en az miktar + birim fiyat, KDV haric).
class _TierRow {
  _TierRow({String qty = '', String price = ''})
      : qtyC = TextEditingController(text: qty),
        priceC = TextEditingController(text: price);
  final TextEditingController qtyC;
  final TextEditingController priceC;
  final key = UniqueKey();

  double? get minQty => double.tryParse(unformatInput(qtyC.text));
  double? get price => double.tryParse(unformatInput(priceC.text));

  void dispose() {
    qtyC.dispose();
    priceC.dispose();
  }
}

class ProductFormPage extends StatefulWidget {
  const ProductFormPage(
      {super.key,
      this.id,
      this.initialBarcode,
      this.initialTracking,
      this.returnId = false,
      this.repository});
  final String? id;

  /// Yeni urunde onceden dolu gelen barkod/takip turu (barkod taramasindan).
  final String? initialBarcode;
  final String? initialTracking;

  /// true: kayitta sayfa kapanir ve olusan urunun id'si doner (push ile acilir).
  final bool returnId;
  final ProductRepository? repository;

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  late final ProductRepository _repo = widget.repository ?? ProductRepository();
  final _formKey = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  String _currency = 'TRY';
  String _costCurrency = 'TRY';
  String _tracking = 'none'; // none | serial | lot (UTS)
  /// Lot/seri girisinde SKT zorunlu mu (depo girisinde aranir).
  bool _requiresExpiry = false;
  final _shelfLife = TextEditingController();

  /// Kademeli iskonto satirlari (miktar esigi -> iskonto %).
  final _tiers = <_TierRow>[];

  /// Fiyat giris modu (alis/satis ayri). Kayitta her zaman KDV haric gider.
  final _vat = {'price': VatMode.excl, 'cost': VatMode.excl};
  bool _isActive = true;
  bool _isFeatured = false;
  String? _image;
  bool _loading = true, _saving = false, _uploading = false;

  /// Duzenlenecek urun yuklenemediyse hata metni: form ACILMAZ (bos formu
  /// kaydetmek urunu varsayilanlarla ezer).
  String? _loadError;

  /// Kaydedilmemis degisiklik (yukleme sirasinda doldurulanlar sayilmaz).
  bool _dirty = false;
  bool _submitted = false;

  bool get _isEdit => widget.id != null;

  void _touch() {
    if (_loading || _dirty || !mounted) return;
    setState(() => _dirty = true);
  }

  /// setState + kirli isareti (secim/anahtar degisiklikleri).
  void _change(VoidCallback fn) => setState(() {
        fn();
        if (!_loading) _dirty = true;
      });

  /// Sirketin mevcut kategorileri (kategori alaninda otomatik tamamlama).
  List<String> _categories = const [];

  static const _keys = [
    'name',
    'sku',
    'barcode',
    'code',
    'brand',
    'category',
    'unit',
    'price',
    'cost',
    'tax_rate',
    'discount_rate',
    'description'
  ];
  static const _money = {'price', 'cost'};
  static const _numeric = {'price', 'cost', 'tax_rate', 'discount_rate'};

  @override
  void initState() {
    super.initState();
    for (final k in _keys) {
      _c[k] = TextEditingController()..addListener(_touch);
    }
    _shelfLife.addListener(_touch);
    // KDV orani degisince "KDV dahil/haric karsiligi" ipucu tazelensin.
    _c['tax_rate']!.addListener(() {
      if (mounted) setState(() {});
    });
    _loadCategories();
    _loadRates();
    if (widget.id == null) {
      _c['unit']!.text = 'adet';
      _c['barcode']!.text = widget.initialBarcode?.trim() ?? '';
      if (const {'serial', 'lot'}.contains(widget.initialTracking)) {
        _tracking = widget.initialTracking!;
      }
      _loading = false;
    } else {
      _load();
    }
  }

  /// Mevcut kategoriler alinamazsa alan duz metin olarak calismaya devam eder.
  Future<void> _loadCategories() async {
    try {
      final f = await _repo.facets();
      final cats = ((f['categories'] as List?) ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
      if (mounted && cats.isNotEmpty) setState(() => _categories = cats);
    } catch (_) {
      // sessiz: oneri olmadan serbest metin
    }
  }

  Future<void> _load() async {
    if (_loadError != null) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final m = await _repo.detail(widget.id!);
      if (!mounted) return;
      for (final k in _keys) {
        _c[k]!.text =
            _money.contains(k) ? numToInput(m[k]) : (m[k]?.toString() ?? '');
      }
      _currency = (m['currency'] ?? 'TRY').toString();
      _costCurrency = (m['cost_currency'] ?? 'TRY').toString();
      _tracking = (m['tracking'] ?? 'none').toString();
      _requiresExpiry = m['requires_expiry'] == true;
      _shelfLife.text =
          m['shelf_life_days'] == null ? '' : '${m['shelf_life_days']}';
      _isActive = m['is_active'] != false;
      _isFeatured = m['is_featured'] == true;
      _image = (m['image_url'] ?? '').toString();
      for (final t in _tiers) {
        t.dispose();
      }
      _tiers
        ..clear()
        ..addAll([
          for (final t in parsePriceTiers(m['price_tiers']))
            _newTier(qty: numToInput(t.minQty), price: numToInput(t.unitPrice)),
        ]);
      setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = apiErrorMessage(e);
        });
      }
    }
  }

  _TierRow _newTier({String qty = '', String price = ''}) {
    final r = _TierRow(qty: qty, price: price);
    r.qtyC.addListener(_touch);
    r.priceC.addListener(_touch);
    // Maliyet altinda uyarisi fiyat yazildikca tazelensin.
    r.priceC.addListener(() {
      if (mounted) setState(() {});
    });
    return r;
  }

  /// Kurlar (1 doviz = ? TRY): maliyet ve satis farkli para birimindeyse
  /// "zarar etmeyecegin en dusuk fiyat" ipucu icin. Alinamazsa ipucu
  /// yalniz ayni para biriminde gosterilir; form calismaya devam eder.
  Map<String, double> _rates = const {};

  Future<void> _loadRates() async {
    try {
      final r = await _repo.latestRates();
      if (mounted) setState(() => _rates = r);
    } catch (e) {
      debugPrint('kurlar alinamadi (kademe ipucu): $e');
    }
  }

  /// Kademe icin zarar etmeyecegi en dusuk birim fiyat (satis para
  /// biriminde, KDV haric). Maliyet KDV dahil girildiyse KDV'si dusulur.
  double? get _breakEven {
    final t = _c['cost']!.text.trim();
    if (t.isEmpty) return null;
    final cost = _vat['cost'] == VatMode.incl
        ? vatExclusive(_num(t), _taxRate)
        : _num(t);
    return breakEvenUnitPrice(
        cost: cost,
        costCurrency: _costCurrency,
        priceCurrency: _currency,
        rates: _rates);
  }

  void _addTier() => _change(() => _tiers.add(_newTier()));

  void _removeTier(_TierRow r) {
    _change(() => _tiers.remove(r));
    r.dispose();
  }

  @override
  void dispose() {
    for (final t in _tiers) {
      t.dispose();
    }
    _shelfLife.dispose();
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickImage() async {
    final f = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (f == null) return;
    setState(() => _uploading = true);
    try {
      final url = await _repo.uploadImage(f);
      if (mounted) _change(() => _image = url);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  double _num(String s) => double.tryParse(unformatInput(s)) ?? 0;

  Future<void> _scanBarcode() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.isEmpty || !mounted) return;
    // GS1 DataMatrix (parti/SKT iceren uzun kod) okutulursa yalniz GTIN yazilir.
    _change(() => _c['barcode']!.text = productBarcodeOf(code));
  }

  /// Dogrulama basarisizsa ilk hatali alana kaydirir (SnackBar alttaki
  /// Kaydet seridini ortmesin diye mesaj yerine alanin kendisi gosterilir).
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
    final target = first;
    if (target != null) {
      Scrollable.ensureVisible(target,
          alignment: 0.2, duration: const Duration(milliseconds: 250));
    }
  }

  Future<void> _save() async {
    if (_saving || _uploading) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _submitted = true);
      _scrollToFirstError();
      return;
    }
    final body = <String, dynamic>{
      'name': _c['name']!.text.trim(),
      'currency': _currency,
      'cost_currency': _costCurrency,
      'tracking': _tracking,
      'requires_expiry': _tracking != 'none' && _requiresExpiry,
      'shelf_life_days':
          _tracking == 'none' ? null : int.tryParse(_shelfLife.text.trim()),
      'is_active': _isActive,
      'is_featured': _isFeatured,
      if ((_image ?? '').isNotEmpty) 'image_url': _image,
    };
    for (final k in _keys) {
      if (k == 'name') continue;
      final t = _c[k]!.text.trim();
      if (_numeric.contains(k)) {
        // Fiyat/oran kolonlari NOT NULL: duzenlemede bos = 0 (temizlenebilir),
        // olusturmada bos gonderilmez (API varsayilani).
        if (t.isEmpty) {
          if (_isEdit) body[k] = 0;
          continue;
        }
        // KDV dahil girilen fiyat KDV haric olarak kaydedilir.
        body[k] = _money.contains(k) && _vat[k] == VatMode.incl
            ? vatExclusive(_num(t), _taxRate)
            : _num(t);
      } else {
        // Metin: duzenlemede bos alan null gider (marka, barkod, aciklama
        // silinebilir); birim NOT NULL.
        putText(body, k, t, editing: _isEdit, nullable: k != 'unit');
      }
    }
    // Kademeler her zaman tum liste olarak gider (duzenlemede bos = temizle).
    final tiers = [
      for (final t in _tiers) PriceTier(t.minQty ?? 0, t.price ?? 0).toJson(),
    ];
    if (_isEdit || tiers.isNotEmpty) body['price_tiers'] = tiers;
    setState(() => _saving = true);
    try {
      Map<String, dynamic>? created;
      if (widget.id == null) {
        created = await _repo.create(body);
      } else {
        await _repo.update(widget.id!, body);
      }
      if (!mounted) return;
      _snack(widget.id == null
          ? context.l10n.productsFormCreatedSnack
          : context.l10n.productsFormUpdatedSnack);
      setState(() => _dirty = false);
      if (widget.returnId) return context.pop(created?['id']?.toString());
      widget.id == null
          ? context.goProducts()
          : context.goProductDetail('${widget.id}');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  void _goBack() {
    if (widget.returnId) return context.pop();
    widget.id == null
        ? context.goProducts()
        : context.goProductDetail('${widget.id}');
  }

  /// "Vazgeç": kirliyse onay. Bu context guard'in ustunde oldugu icin onay
  /// burada sorulur; sonra cikis zorlanir.
  Future<void> _close() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    setState(() => _dirty = false);
    if (widget.returnId) return context.pop();
    await UnsavedChangesGuard.leave(context, force: true, fallback: _goBack);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.id == null
        ? context.l10n.productsNewButton
        : context.l10n.productsFormEditTitle;
    if (_loading) {
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      final err = HanioError(message: _loadError, onRetry: _load);
      return isWide(context) ? err : Scaffold(body: err);
    }
    return UnsavedChangesGuard(dirty: _dirty, child: _page(title));
  }

  Widget _page(String title) {
    final p = context.palette;
    if (isWide(context)) {
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
              color: p.surface,
              border: Border(bottom: BorderSide(color: p.line))),
          child: Row(children: [
            IconButton(
                tooltip: context.l10n.productsFormBack,
                icon: Icon(Icons.arrow_back, color: p.onSurface),
                onPressed: _close),
            const SizedBox(width: 4),
            Text(title, style: context.type.kpi),
          ]),
        ),
        Expanded(child: _body()),
        _footer(context),
      ]);
    }
    // Mobil: Kaydet/Vazgec altta sabit (HanioBottomBar hub/guvenli alani
    // kendisi hesaplar).
    return Scaffold(
        body: Column(children: [
      Expanded(child: _body()),
      _footer(context),
    ]));
  }

  Widget _body() {
    final p = context.palette;
    return Form(
      key: _formKey,
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.id == null &&
                        (widget.initialBarcode ?? '').isNotEmpty) ...[
                      _prefillNote(),
                      const SizedBox(height: 14),
                    ],
                    // Görsel + Ürün adı
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _imagePicker(),
                          const SizedBox(width: 13),
                          Expanded(
                            child: _labeled(
                                context.l10n.productsFormName,
                                _input('name',
                                    hint: context.l10n.productsFormNameHint,
                                    required: true)),
                          ),
                        ]),
                    const SizedBox(height: 14),
                    _labeled(
                      context.l10n.productsFormBarcode,
                      _input(
                        'barcode',
                        hint: context.l10n.productsFormBarcodeHint,
                        kb: TextInputType.number,
                        suffixIcon: IconButton(
                          tooltip: context.l10n.productsFormScanTooltip,
                          icon: Icon(Icons.qr_code_scanner, color: p.ink2),
                          onPressed: _scanBarcode,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _labeled(
                        context.l10n.productsFieldCategory,
                        CategoryField(
                          controller: _c['category']!,
                          categories: _categories,
                          style: context.type.body,
                          decoration:
                              _dec(context.l10n.productsFormCategoryHint),
                        )),
                    const SizedBox(height: 14),
                    _labeled(context.l10n.productsFormTracking, _trackingSel()),
                    if (_tracking != 'none') ...[
                      const SizedBox(height: 10),
                      _expiryFields(p),
                    ],
                    const SizedBox(height: 14),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: _labeled(
                                  context.l10n.productsFormSku,
                                  _input('sku',
                                      hint: widget.id == null
                                          ? context.l10n.productsFormSkuHintNew
                                          : context
                                              .l10n.productsFormSkuHintEdit))),
                          const SizedBox(width: 10),
                          Expanded(
                              child: _labeled(
                                  context.l10n.productsFormCode,
                                  _input('code',
                                      hint: context.l10n.productsFormCode))),
                        ]),
                    const SizedBox(height: 14),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: _labeled(
                                  context.l10n.productsFieldBrand,
                                  _input('brand',
                                      hint: context.l10n.productsFieldBrand))),
                          const SizedBox(width: 10),
                          Expanded(
                              child: _labeled(
                                  context.l10n.productsInfoUnit,
                                  _input('unit',
                                      hint:
                                          context.l10n.productsFormUnitHint))),
                        ]),
                    const SizedBox(height: 14),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: _labeled(
                                  context.l10n.productsFormVatRate,
                                  _input('tax_rate',
                                      hint:
                                          context.l10n.productsFormVatRateHint,
                                      kb: const TextInputType.numberWithOptions(
                                          decimal: true),
                                      validator: (v) => percentText(v)))),
                          const SizedBox(width: 10),
                          Expanded(
                              child: _labeled(
                                  context.l10n.productsFormDiscount,
                                  _input('discount_rate',
                                      hint:
                                          context.l10n.productsFormDiscountHint,
                                      kb: const TextInputType.numberWithOptions(
                                          decimal: true),
                                      validator: (v) => percentText(v)))),
                        ]),
                    const SizedBox(height: 14),
                    _tiersBox(),
                    const SizedBox(height: 14),
                    _priceBox(
                      icon: Icons.shopping_cart_outlined,
                      iconBg: p.accentBg,
                      iconColor: p.accentInk,
                      title: context.l10n.productsPriceCost,
                      key: 'cost',
                      currency: _costCurrency,
                      onCurrency: (v) => _change(() => _costCurrency = v),
                    ),
                    const SizedBox(height: 14),
                    _priceBox(
                      icon: Icons.local_offer_outlined,
                      iconBg: p.primaryTint,
                      iconColor: p.primaryInk,
                      title: context.l10n.productsPriceSale,
                      key: 'price',
                      currency: _currency,
                      onCurrency: (v) => _change(() => _currency = v),
                    ),
                    const SizedBox(height: 14),
                    _descBox(),
                    const SizedBox(height: 14),
                    _statusBox(),
                  ]),
            ),
          ),
        ],
      ),
    );
  }

  /// Barkod taramasindan gelindiginde neyin dolu geldigini soyler.
  Widget _prefillNote() {
    final p = context.palette;
    final tracking = switch (widget.initialTracking) {
      'serial' => context.l10n.productsFormPrefillSerial,
      'lot' => context.l10n.productsFormPrefillLot,
      _ => '',
    };
    return Container(
      key: const ValueKey('prefill-note'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
          color: p.primaryTint, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.qr_code_2, size: 18, color: p.primaryInk),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            context.l10n.productsFormPrefillNote(tracking),
            style: context.type.label
                .copyWith(fontWeight: FontWeight.w400, color: p.primaryInk),
          ),
        ),
      ]),
    );
  }

  Widget _labeled(String label, Widget field) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: context.type.label),
      const SizedBox(height: 6),
      field,
    ]);
  }

  InputDecoration _dec(String? hint, {Widget? suffixIcon}) {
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
      suffixIcon: suffixIcon,
    );
  }

  Widget _input(String key,
      {String? hint,
      bool required = false,
      int lines = 1,
      TextInputType? kb,
      Widget? suffixIcon,
      String? Function(String?)? validator}) {
    return TextFormField(
      controller: _c[key],
      keyboardType: lines > 1 ? TextInputType.multiline : kb,
      textInputAction:
          lines > 1 ? TextInputAction.newline : TextInputAction.next,
      maxLines: lines,
      style: context.type.body,
      decoration: _dec(hint, suffixIcon: suffixIcon),
      validator: (v) {
        if (required) {
          final r = requiredText(v);
          if (r != null) return r;
        }
        return validator?.call(v);
      },
    );
  }

  double get _taxRate => _num(_c['tax_rate']!.text);

  /// Modu degistirirken girilen tutari cevir: ayni fiyat korunur.
  void _setVat(String key, VatMode m) {
    if (_vat[key] == m) return;
    setState(() {
      final t = _c[key]!.text.trim();
      if (t.isNotEmpty) {
        final v = _num(t);
        _c[key]!.text = numToInput(m == VatMode.incl
            ? vatInclusive(v, _taxRate)
            : vatExclusive(v, _taxRate));
      }
      _vat[key] = m;
    });
  }

  Widget _moneyInput(String key) {
    return TextFormField(
      controller: _c[key],
      onChanged: (_) => setState(() {}),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      inputFormatters: [ThousandsInputFormatter()],
      validator: (v) => amountText(v),
      style: context.type.body,
      decoration: _dec(context.l10n.productsFormAmountHint),
    );
  }

  /// SKT kurali: depo girisinde partiye SKT zorunlu mu + raf omru (gun).
  /// Raf omru verilirse SKT yazilmayan partide uretim tarihinden hesaplanir.
  Widget _expiryFields(AppPalette p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _requiresExpiry,
              onChanged: (v) => _change(() => _requiresExpiry = v),
              title: Text(context.l10n.productsFormExpiryRequired,
                  style: context.type.bodySm.copyWith(
                      fontWeight: FontWeight.w700, color: p.onSurface)),
              subtitle: Text(context.l10n.productsFormExpiryRequiredHint,
                  style: context.type.caption),
            )),
        TextField(
          controller: _shelfLife,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: context.type.body,
          decoration: _dec(context.l10n.productsFormShelfLifeHint),
        ),
      ]),
    );
  }

  /// Takip turu: seri/lot takipli urunde satis teslimatinda numara girmek
  /// zorunludur; numaralar Seri / Lot Takibi ekraninda sorgulanir.
  Widget _trackingSel() {
    final p = context.palette;
    return DropdownButtonFormField<String>(
      initialValue: _tracking,
      isExpanded: true,
      style: context.type.body,
      dropdownColor: p.surface,
      icon: Icon(Icons.expand_more, size: 18, color: p.ink3),
      decoration: _dec(null),
      items: [
        DropdownMenuItem(
            value: 'none', child: Text(context.l10n.productsFormTrackingNone)),
        DropdownMenuItem(
            value: 'serial',
            child: Text(context.l10n.productsFormTrackingSerial)),
        DropdownMenuItem(
            value: 'lot', child: Text(context.l10n.productsFormTrackingLot)),
      ],
      onChanged: (v) => _change(() => _tracking = v ?? 'none'),
    );
  }

  Widget _currencySel(String value, ValueChanged<String> onChanged) {
    final p = context.palette;
    return SizedBox(
      width: 96,
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isDense: true,
        isExpanded: true,
        style: context.type.body,
        dropdownColor: p.surface,
        icon: Icon(Icons.expand_more, size: 18, color: p.ink3),
        decoration: _dec(null),
        items: const [
          DropdownMenuItem(value: 'TRY', child: Text('TRY')),
          DropdownMenuItem(value: 'USD', child: Text('USD')),
          DropdownMenuItem(value: 'EUR', child: Text('EUR')),
        ],
        onChanged: (v) => onChanged(v ?? 'TRY'),
      ),
    );
  }

  Widget _imagePicker() {
    final p = context.palette;
    final url = _image ?? '';
    final hasImg = url.isNotEmpty;
    final tip = hasImg
        ? context.l10n.productsImageChange
        : context.l10n.productsFormImageAdd;
    return Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        label: tip,
        child: InkWell(
          onTap: _uploading ? null : _pickImage,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            width: 82,
            height: 82,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: p.line2, width: 2),
            ),
            child: _uploading
                ? const Center(
                    child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2)))
                : (hasImg
                    ? Image.network(url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            Icon(Icons.broken_image_outlined, color: p.ink3))
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            Icon(Icons.add_photo_alternate_outlined,
                                size: 22, color: p.ink3),
                            const SizedBox(height: 5),
                            Text(context.l10n.productsFormImage,
                                style: context.type.micro
                                    .copyWith(fontWeight: FontWeight.w700)),
                          ])),
          ),
        ),
      ),
    );
  }

  Widget _priceBox({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String key,
    required String currency,
    required ValueChanged<String> onCurrency,
  }) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: p.line2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
                color: iconBg, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Text(title,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
          ),
          // Dar telefonda baslikla sigmazsa anahtar kuculur (tasma yok).
          Flexible(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: VatModeToggle(
                    mode: _vat[key]!, onChanged: (m) => _setVat(key, m)),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _moneyInput(key)),
          const SizedBox(width: 7),
          _currencySel(currency, onCurrency),
        ]),
        if (_c[key]!.text.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          VatHint(
              mode: _vat[key]!,
              amount: _num(_c[key]!.text),
              ratePct: _taxRate,
              currency: currency),
        ],
      ]),
    );
  }

  /// Kademeli fiyat: miktar esigine gore birim fiyat (urunun para biriminde,
  /// KDV haric; API kurali: en fazla 10, miktar > 0 ve tekil, fiyat > 0).
  /// Fiyat alaninin ipucu zarar etmeden satilabilecek en dusuk fiyattir.
  Widget _tiersBox() {
    final p = context.palette;
    final l = context.l10n;
    final floor = _breakEven;
    final priceHint = floor == null
        ? l.productsTiersPrice
        : l.productsTiersPriceMin(money(floor));
    return Container(
      key: const ValueKey('price-tiers'),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: p.line2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.stacked_bar_chart, size: 16, color: p.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(l.productsTiersTitle,
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(l.productsTiersHint(_currency), style: context.type.caption),
        if (floor != null && _tiers.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(l.productsTiersBreakEven(money(floor, currency: _currency)),
              key: const ValueKey('tier-break-even'),
              style: context.type.caption),
        ],
        for (final t in _tiers) ...[
          const SizedBox(height: 10),
          Row(
              key: t.key,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: t.qtyC,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    style: context.type.body,
                    decoration: _dec(l.productsTiersMinQty),
                    validator: (v) => _tierQtyError(t, v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: t.priceC,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [ThousandsInputFormatter()],
                    style: context.type.body,
                    decoration: _dec(priceHint),
                    validator: (v) =>
                        amountText(v, required: true, allowZero: false),
                  ),
                ),
                IconButton(
                  tooltip: l.productsTiersRemove,
                  icon: Icon(Icons.delete_outline, size: 20, color: p.ink3),
                  onPressed: () => _removeTier(t),
                ),
              ]),
          if (floor != null && (t.price ?? 0) > 0 && t.price! < floor)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.productsTiersBelowCost,
                  style: context.type.caption.copyWith(color: p.danger)),
            ),
        ],
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _tiers.length >= maxPriceTiers ? null : _addTier,
            icon: const Icon(Icons.add, size: 18),
            label: Text(l.productsTiersAdd),
          ),
        ),
      ]),
    );
  }

  String? _tierQtyError(_TierRow row, String? v) {
    final err = amountText(v, required: true, allowZero: false);
    if (err != null) return err;
    final q = parseNum(v);
    final dup = _tiers.any((o) => !identical(o, row) && o.minQty == q);
    return dup ? context.l10n.productsTiersDuplicate : null;
  }

  Widget _descBox() {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.notes_outlined, size: 16, color: p.primary),
          const SizedBox(width: 8),
          Text(context.l10n.productsDescriptionTitle,
              style: context.type.bodySm
                  .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
        ]),
        const SizedBox(height: 12),
        _input('description',
            hint: context.l10n.productsFormDescriptionHint, lines: 4),
      ]),
    );
  }

  Widget _statusBox() {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: p.line2),
      ),
      child: Column(children: [
        _toggle(context.l10n.productsStatusActive, _isActive,
            (v) => _change(() => _isActive = v)),
        Divider(height: 1, color: p.line),
        _toggle(context.l10n.productsFeatured, _isFeatured,
            (v) => _change(() => _isFeatured = v)),
      ]),
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) {
    final p = context.palette;
    return Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          activeThumbColor: p.primary,
          title: Text(label,
              style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
          value: value,
          onChanged: onChanged,
        ));
  }

  /// Kaydet/Vazgec seridi. Gorsel yuklenirken kayit kapali.
  Widget _footer(BuildContext context) {
    final wide = isWide(context);
    final cancel = HanioButton(context.l10n.commonCancelForm,
        tone: HanioTone.neutral,
        expand: !wide,
        onPressed: _saving ? null : _close);
    final save = HanioButton(context.l10n.commonSave,
        expand: !wide, loading: _saving, onPressed: _uploading ? null : _save);
    return HanioBottomBar(
      child: wide
          ? Row(children: [cancel, const Spacer(), save])
          : Row(children: [
              Expanded(child: cancel),
              const SizedBox(width: 10),
              Expanded(child: save),
            ]),
    );
  }
}
