import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/widgets/partner_picker.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/vat_mode.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/l10n.dart';
import '../../bundles/bundles_module.dart';
import '../../products/products_module.dart'
    show PriceTier, parsePriceTiers, activeTier, nextTier, breakEvenUnitPrice;
import '../data/order_repository.dart';
import '../logic/custom_total.dart';
import '../logic/payment_plan.dart';
import '../logic/purchase_lines.dart';
import '../logic/quote_options.dart';
import '../../documents/documents_module.dart';
import '../../settings/settings_module.dart';
import '../orders_module.dart';

class OrderFormPage extends StatefulWidget {
  /// [id] verilirse kaydedilmis TASLAK teklif duzenlenir (PUT /orders/:id).
  const OrderFormPage({super.key, this.id, this.repository});
  final String? id;

  /// Verilmezse API'ye giden [OrderRepository] kullanilir (onizleme/test icin mock).
  final OrderRepository? repository;

  @override
  State<OrderFormPage> createState() => _OrderFormPageState();
}

/// Sipariş kalemi: ürün + miktar + satır iskontosu (%) + iskontolu adet.
/// Satışta birim fiyat, KDV ve kampanya oranı seçili üründen gelir. Alışta
/// birim fiyat ve KDV % kalemin kendi alanlarıdır (bkz. logic/purchase_lines.dart):
/// fiyat varsayılan olarak kartın ALIŞ maliyeti, kayıtlı alışta kayıttaki fiyat.
class _ItemRow {
  String? productId;
  final qtyC = TextEditingController(text: '1');
  final discC = TextEditingController(); // İskonto (%)
  final discQtyC = TextEditingController(); // İskontolu adet (boş = tümü)
  // Alış: birim fiyat (KDV hariç, form para biriminde) ve KDV %.
  final priceC = TextEditingController();
  final vatC = TextEditingController();
  // Alış: eski kayıttaki satır iskontosu (mutlak, KDV hariç); korunur, aynen gider.
  double legacyDisc = 0;
  double? legacyDiscQty;
  // Dogrulama hatasinda karta kaydirmak icin.
  final cardKey = GlobalKey();

  double get qty => double.tryParse(unformatInput(qtyC.text)) ?? 0;
  double get lineDisc => double.tryParse(unformatInput(discC.text)) ?? 0;

  /// İskontonun uygulandığı adet: boşsa ya da miktarı aşıyorsa tüm miktar
  /// (örn. 20 adetin yalnız 3'ü iskontolu).
  double get discQty {
    final v = double.tryParse(unformatInput(discQtyC.text));
    if (v == null || v < 0 || v >= qty) return qty;
    return v;
  }

  /// İskonto miktarın yalnız bir kısmına mı uygulanıyor?
  bool get partialDisc => lineDisc != 0 && discQty < qty;

  double get price => double.tryParse(unformatInput(priceC.text)) ?? 0;
  double get vat => double.tryParse(unformatInput(vatC.text)) ?? 0;

  void dispose() {
    qtyC.dispose();
    discC.dispose();
    discQtyC.dispose();
    priceC.dispose();
    vatC.dispose();
  }
}

/// Paket bileşeni: ürün (ya da kategori — bkz. categoryProduct) + paket BAŞINA miktar.
/// Kategori bileşeninde müşteri miktarı kategorideki ürünlerden teslimatta seçer.
class _GroupLine {
  _GroupLine(this.product, this.perPackage);
  final Map<String, dynamic> product;
  double perPackage;

  String? get category => categoryOf(product);
  String get productId => '${product['id']}';
  String get name => (product['name'] ?? '').toString();
  String get unit => (product['unit'] ?? '').toString();
}

/// Teklife eklenmiş paket. Kayıtta bileşenleri ayrı kalemlere açılır ve
/// group_key ile bağlanır; paket fiyatını kalemlere sunucu dağıtır.
///
/// Fiyat: elle girildiyse o; bileşenler değiştiyse tanımdaki indirim oranı
/// yeni liste toplamına uygulanır; aksi halde paket tanımındaki fiyat.
class _BundleGroup {
  _BundleGroup({
    required this.key,
    required this.bundleId,
    required this.name,
    required this.lines,
    required this.bundlePrice,
    required this.bundleCurrency,
    this.ratio,
  });

  final String key;
  final String? bundleId;
  final String name;
  final List<_GroupLine> lines;
  final double bundlePrice; // paket başına, KDV hariç, bundleCurrency cinsinden
  final String bundleCurrency;
  final double? ratio; // tanımdaki paket fiyatı / liste toplamı (ekleme anında)

  double count = 1;
  bool expanded = false;
  bool linesEdited = false;
  double?
      overridePrice; // elle girilen paket fiyatı (KDV hariç, form para biriminde)
  VatMode vat = VatMode.excl; // fiyat kutusuna KDV dahil mi yazılıyor
  final priceC = TextEditingController();

  bool get customized => linesEdited || overridePrice != null;

  void dispose() => priceC.dispose();
}

/// Opsiyonlu teklifin bir opsiyonu (2-4). Formun para birimi, kalemleri ve
/// odeme plani alanlari her zaman AKTIF opsiyonu tasir; sekme degisince aktif
/// alanlar taslaga yazilir (_stash) ve secilenin taslagi alanlara yuklenir.
class _OptionDraft {
  _OptionDraft({String label = ''})
      : labelC = TextEditingController(text: label);

  final TextEditingController labelC;
  bool recommended = false;
  String currency = 'TRY';
  String fxText = '';
  List<Object> lines = [];
  String pay = 'tek';
  int installments = 3;
  String instText = '3';
  DateTime? firstDue;
  Map<int, DateTime> dueOverrides = {};
  Map<int, double> amountOverrides = {};
  // Opsiyonun ozel toplami (bos = yok) ve KDV dahil mi.
  String customText = '';
  bool customIncl = true;

  /// Son hesaplanan genel toplam ve TRY kuru (sekme ozeti icin).
  double grand = 0;
  double fx = 1;
}

class _OrderFormPageState extends State<OrderFormPage> {
  late final OrderRepository _repo = widget.repository ?? OrderRepository();

  List<Map<String, dynamic>> _products = const [];
  bool _loading = true;
  String? _loadError;

  final _formKey = GlobalKey<FormState>();
  final _partnerKey = GlobalKey();
  final _productsKey = GlobalKey();
  final _fxKey = GlobalKey();
  final _planKey = GlobalKey();
  final _customKey = GlobalKey();

  String _direction = 'sale'; // sale | purchase
  String? _customerId;
  String _customerName = '';
  // Secili partnerin kaydi (is_customer / is_supplier): yon degisince
  // uygunlugu bilinsin.
  Map<String, dynamic>? _partner;
  String? _partnerError;

  // Yetkili kişi (baglanti); null = belirtilmedi.
  List<Map<String, dynamic>> _contacts = const [];
  bool _contactsLoading = false;
  String? _contactsError;
  String? _contactId;

  // Kaydedilmemis degisiklik: yuklemedeki form imzasiyla karsilastirilir.
  String? _initialSig;
  bool _saved = false;
  // "Geri al" icin kaldirilan kalemler; sayfa kapaninca dispose edilir.
  final List<Object> _trash = [];

  DateTime _orderDate = DateTime.now();
  String _currency = 'TRY';
  final _fxC = TextEditingController();
  Map<String, double> _rates = const {};
  static const _status = 'draft'; // durum: statik taslak

  /// Kalemler form sırasıyla: normal satırlar (_ItemRow) ve paketler (_BundleGroup).
  final List<Object> _lines = [_ItemRow()];
  Iterable<_ItemRow> get _items => _lines.whereType<_ItemRow>();
  Iterable<_BundleGroup> get _groups => _lines.whereType<_BundleGroup>();

  /// Gösterim ve kayıt sırası: önce tekli kalemler, sonra paketler (paketin
  /// altına tekli kalem gelmez; detay/PDF/özet de bu sırayla gösterir).
  List<Object> get _ordered => [..._items, ..._groups];
  int _groupSeq = 0;

  String _pay = 'tek'; // tek | vadeli
  int _installments = 3;
  final _instC = TextEditingController(text: '3');

  // Odeme takvimi: ilk vade + elle degistirilen taksit tarih/tutarlari.
  DateTime? _firstDue; // null = varsayilan (tek: siparis tarihi, vadeli: +1 ay)
  final Map<int, DateTime> _dueOverrides = {};
  final Map<int, double> _amountOverrides = {};
  final List<TextEditingController> _amountCs = [];
  // Ozel toplam (genel iskonto): bos = hesaplanan toplam. Bkz. logic/custom_total.dart.
  final _customC = TextEditingController();
  bool _customIncl = true;
  final List<FocusNode> _amountFocus = [];

  bool _noteOpen = false;
  // Teklife eklenen sozlesme (yalniz satis); imzaya gonderilirken dondurulur.
  String? _contractId;
  String _contractName = '';
  final _notes = TextEditingController();

  bool _submitting = false;

  /// Opsiyonlu teklif: bos = opsiyonsuz (sekme yok). Aktif opsiyonun alanlari
  /// formun kendi alanlarindadir; digerleri taslakta.
  final List<_OptionDraft> _opts = [];
  int _active = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loadError != null) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final pr = await _repo.products();
      Map<String, double> rates = const {};
      try {
        rates = await _repo.latestRates();
      } catch (_) {
        // Kur alinamazsa doviz secildiginde kur elle girilir (alan zorunlu).
      }
      Map<String, dynamic>? order;
      if (_isEdit) order = await _repo.detail(widget.id!);
      // Duzenlenen teklifin partner adi: siparis yanitindan, yoksa tek kayittan.
      Map<String, dynamic>? partner;
      var name = (order?['customer_name'] ?? '').toString();
      final ocid = (order?['customer_id'] ?? '').toString();
      if (ocid.isNotEmpty) {
        try {
          partner = await _repo.customerDetail(ocid);
          if (name.isEmpty) name = (partner['name'] ?? '').toString();
        } catch (_) {
          // Ad cozulemezse alan "Kayıtlı partner" gosterir; secim korunur.
        }
      }
      if (!mounted) return;
      setState(() {
        _products = pr;
        _rates = rates;
        if (order != null) _applyOrderOptions(order);
        _customerName = name;
        _partner = partner;
        _loading = false;
        _initialSig = _sig();
      });
      if (order != null && _customerId != null && _customerId!.isNotEmpty) {
        _loadContacts(_customerId!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = apiErrorMessage(e);
      });
    }
  }

  /// Formun kayda giden durumunun ozeti: yuklemedekinden farkliysa kirli.
  String _sig() => [
        _direction,
        _customerId,
        _contactId,
        _orderDate.toIso8601String(),
        _currency,
        _fxC.text,
        _linesSig(_lines),
        _pay,
        _instC.text,
        _firstDue?.toIso8601String(),
        _dueOverrides.toString(),
        _amountOverrides.toString(),
        _customC.text,
        _customIncl,
        _noteOpen ? _notes.text : '',
        _contractId,
        // Opsiyonlar: aktifin etiketi + digerlerinin taslagi.
        _opts.length,
        for (var i = 0; i < _opts.length; i++)
          i == _active
              ? '${_opts[i].labelC.text}:${_opts[i].recommended}'
              : _draftSig(_opts[i]),
      ].join('|');

  String _linesSig(Iterable<Object> lines) => [
        for (final e in [
          ...lines.whereType<_ItemRow>(),
          ...lines.whereType<_BundleGroup>()
        ])
          if (e is _ItemRow)
            'i:${e.productId}:${e.qtyC.text}:${e.discC.text}:${e.discQtyC.text}:'
                '${e.priceC.text}:${e.vatC.text}:${e.legacyDisc}'
          else if (e is _BundleGroup)
            'g:${e.key}:${e.count}:${e.priceC.text}:${e.vat}:'
                '${e.lines.map((l) => '${l.productId}x${l.perPackage}').join(',')}',
      ].join(';');

  String _draftSig(_OptionDraft d) => [
        d.labelC.text,
        d.recommended,
        d.currency,
        d.fxText,
        _linesSig(d.lines),
        d.pay,
        d.instText,
        d.firstDue?.toIso8601String(),
        d.dueOverrides.toString(),
        d.amountOverrides.toString(),
        d.customText,
        d.customIncl,
      ].join('~');

  bool get _dirty => !_saved && _initialSig != null && _sig() != _initialSig;

  @override
  void dispose() {
    _notes.dispose();
    _fxC.dispose();
    _customC.dispose();
    _instC.dispose();
    for (final c in _amountCs) {
      c.dispose();
    }
    for (final f in _amountFocus) {
      f.dispose();
    }
    for (final it in _items) {
      it.dispose();
    }
    for (final g in _groups) {
      g.dispose();
    }
    for (var i = 0; i < _opts.length; i++) {
      // Aktif opsiyonun satirlari yukarida (_lines) kapatildi.
      if (i != _active) _trash.addAll(_opts[i].lines);
      _trash.add(_opts[i].labelC);
    }
    for (final e in _trash) {
      if (e is _ItemRow) e.dispose();
      if (e is _BundleGroup) e.dispose();
      if (e is TextEditingController) e.dispose();
    }
    super.dispose();
  }

  bool get _isEdit => widget.id != null;

  /// Kaydedilmis teklifi forma yukler. Tutarlar korunur: tekli satirda iskonto
  /// %'si, urunun bugunku fiyatina gore satir tutari ayni kalacak sekilde
  /// hesaplanir; pakette kayitli paket fiyati aynen kullanilir.
  void _applyOrder(Map<String, dynamic> o) {
    _direction = (o['direction'] ?? 'sale') == 'purchase' ? 'purchase' : 'sale';
    _customerId = (o['customer_id'] ?? '').toString();
    final ct = (o['contact_id'] ?? '').toString();
    _contactId = ct.isEmpty ? null : ct;
    final d = DateTime.tryParse('${o['order_date']}')?.toUtc();
    if (d != null) _orderDate = DateTime(d.year, d.month, d.day);
    _currency = (o['currency'] ?? 'TRY').toString();
    final fx = parseNum(o['fx_rate_to_try']) ?? 0;
    _fxC.text = _currency == 'TRY' || fx <= 0 ? '' : numToInput(fx);
    final ctId = (o['contract_template_id'] ?? '').toString();
    _contractId = ctId.isEmpty ? null : ctId;
    if (_contractId != null) _loadContractName(_contractId!);
    final notes = (o['notes'] ?? '').toString();
    _noteOpen = notes.isNotEmpty;
    _notes.text = notes;
    _applyInstallments([
      for (final t in (o['installments'] as List?) ?? const [])
        if (t is Map) Map<String, dynamic>.from(t),
    ]);
    final custom = parseNum(o['custom_total']);
    _customC.text = custom == null ? '' : numToInput(custom);
    _customIncl = o['custom_total_includes_vat'] != false;
    if (_isPurchase) return _applyPurchaseLines(o);

    // Kayittaki urun listede yoksa (200 siniri / silinmis) kalemden turet.
    Map<String, dynamic> productOf(Map<String, dynamic> it) {
      // Kategori kalemi: kayittaki liste birim fiyati (form para biriminde) ile.
      final cat = (it['category'] ?? '').toString();
      if (cat.isNotEmpty && (it['product_id'] ?? '').toString().isEmpty) {
        return categoryProduct(cat, {
          'avg_price': it['unit_price'],
          'currency': _currency,
          'tax_rate': it['tax_rate'],
        });
      }
      final pid = '${it['product_id']}';
      final known = _products.where((p) => '${p['id']}' == pid);
      if (known.isNotEmpty) return known.first;
      final m = <String, dynamic>{
        'id': pid,
        'name': it['name_snapshot'],
        'price': it['unit_price'],
        'currency': _currency,
        'tax_rate': it['tax_rate'],
        'unit': '',
      };
      _ensureProducts([m]);
      return m;
    }

    for (final e in _lines) {
      if (e is _ItemRow) e.dispose();
      if (e is _BundleGroup) e.dispose();
    }
    _lines.clear();
    var skipped = 0;
    double tryOf(double v, String c) =>
        _rateToTry(c) > 0 ? v * _rateToTry(c) : v;

    for (final b in orderLineBlocks(o)) {
      // Urunsuz kalem: paket icindeki kategori kalemi duzenlenebilir; serbest kalem degil.
      bool editable(Map it) =>
          (it['product_id'] ?? '').toString().isNotEmpty ||
          (b.isGroup && (it['category'] ?? '').toString().isNotEmpty);
      if (!b.items.every(editable)) {
        skipped += b.items.length;
        continue;
      }
      if (!b.isGroup) {
        final it = b.items.first;
        final q = parseNum(it['quantity']) ?? 0;
        final row = _ItemRow()
          ..productId = '${productOf(it)['id']}'
          ..qtyC.text = numToInput(q);
        final gross = _discountedUnit(row) * q;
        // Genel iskonto payi satir iskontosuna katilmaz (ozel toplamda kalir).
        final base = lineAmount(it);
        // Kayıtta iskontolu adet varsa % yalnız o adede göre hesaplanır.
        final dq = parseNum(it['discount_qty']);
        final partial = dq != null && dq > 0 && dq < q;
        final discGross = partial ? _discountedUnit(row) * dq : gross;
        if (discGross > 0) {
          final pct = (gross - base) / discGross * 100;
          if (pct.abs() >= 0.0001) {
            // Fiyat değişimi %100'ü aşan bir iskonto doğurursa tüm miktara yay.
            if (partial && pct <= 100) {
              row.discC.text = numToInput(double.parse(pct.toStringAsFixed(4)));
              row.discQtyC.text = numToInput(dq);
            } else if (gross > 0) {
              row.discC.text = numToInput(
                  double.parse(((1 - base / gross) * 100).toStringAsFixed(4)));
            }
          }
        }
        _lines.add(row);
        continue;
      }
      final count = b.groupQty > 0 ? b.groupQty : 1.0;
      final lines = [
        for (final it in b.items)
          _GroupLine(productOf(it), (parseNum(it['quantity']) ?? 0) / count),
      ];
      final price = parseNum(b.group!['package_price']) ?? 0;
      final listTry = lines.fold(
        0.0,
        (s, l) =>
            s +
            tryOf(parseNum(l.product['price']) ?? 0,
                    (l.product['currency'] ?? 'TRY').toString()) *
                l.perPackage,
      );
      final bid = (b.group!['bundle_id'] ?? '').toString();
      _lines.add(_BundleGroup(
        key: 'g${++_groupSeq}',
        bundleId: bid.isEmpty ? null : bid,
        name: b.groupName,
        lines: lines,
        bundlePrice: price,
        bundleCurrency: _currency,
        ratio: listTry > 0 ? tryOf(price, _currency) / listTry : null,
      )..count = count);
    }
    if (skipped > 0) {
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _snack(context.l10n.ordersFormSkippedFreeLines(skipped)));
    }
  }

  /// Kayitli ALIS siparisinin kalemleri: birim fiyat, KDV ve (eski kayitta)
  /// satir iskontosu kayittan aynen gelir; urunun satis fiyati ya da bugunku
  /// maliyeti kullanilmaz. Paket bilesenleri tekli kalem olur (alista paket
  /// yok; tutar ayni kalir). Fatura toplami her zaman KDV dahil gosterilir.
  void _applyPurchaseLines(Map<String, dynamic> o) {
    final inv = purchaseInvoiceTotalOf(o);
    _customC.text = inv == null ? '' : numToInput(inv);
    _customIncl = true;
    for (final e in _lines) {
      if (e is _ItemRow) e.dispose();
      if (e is _BundleGroup) e.dispose();
    }
    _lines.clear();
    final r = purchaseLinesFromOrder(o);
    for (final it in r.lines) {
      if (!_products.any((p) => '${p['id']}' == it.productId)) {
        _ensureProducts([
          {
            'id': it.productId,
            'name': it.name,
            'tax_rate': it.taxRate,
            'unit': '',
          }
        ]);
      }
      _lines.add(_ItemRow()
        ..productId = it.productId
        ..qtyC.text = numToInput(it.quantity)
        ..priceC.text = numToInput(it.unitPrice)
        ..vatC.text = numToInput(it.taxRate)
        ..legacyDisc = it.discount
        ..legacyDiscQty = it.discountQty);
    }
    if (_lines.isEmpty) _lines.add(_ItemRow());
    if (r.skipped > 0) {
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _snack(context.l10n.ordersFormSkippedFreeLines(r.skipped)));
    }
  }

  // ---------- opsiyonlar ----------

  /// Kayitli teklifi opsiyonlariyla yukler (opsiyonsuzsa _applyOrder).
  void _applyOrderOptions(Map<String, dynamic> o) {
    final opts = orderOptions(o);
    if (opts.length < 2) return _applyOrder(o);
    for (var i = 0; i < opts.length; i++) {
      _applyOrder(optionAsOrder(o, opts[i]));
      _opts.add(_OptionDraft(label: (opts[i]['label'] ?? '').toString())
        ..recommended = opts[i]['is_recommended'] == true);
      _active = i;
      _stash();
      // Satirlar taslakta: sonraki _applyOrder bunlari kapatmasin.
      _lines.clear();
    }
    _restore(0);
  }

  /// Aktif opsiyonun alanlarini taslagina yazar.
  void _stash() {
    if (_opts.isEmpty) return;
    _opts[_active]
      ..currency = _currency
      ..fxText = _fxC.text
      ..lines = List.of(_lines)
      ..pay = _pay
      ..installments = _installments
      ..instText = _instC.text
      ..firstDue = _firstDue
      ..dueOverrides = Map.of(_dueOverrides)
      ..amountOverrides = Map.of(_amountOverrides)
      ..customText = _customC.text
      ..customIncl = _customIncl
      ..grand = _grand
      ..fx = _currency == 'TRY' ? 1 : _fxRate;
  }

  /// [i]. opsiyonun taslagini forma yukler.
  void _restore(int i) {
    _active = i;
    final d = _opts[i];
    _currency = d.currency;
    _fxC.text = d.fxText;
    _lines
      ..clear()
      ..addAll(d.lines);
    _pay = d.pay;
    _installments = d.installments;
    _instC.text = d.instText;
    _firstDue = d.firstDue;
    _dueOverrides
      ..clear()
      ..addAll(d.dueOverrides);
    _amountOverrides
      ..clear()
      ..addAll(d.amountOverrides);
    _customC.text = d.customText;
    _customIncl = d.customIncl;
  }

  void _switchOption(int i) {
    if (i == _active) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _stash();
      _restore(i);
    });
  }

  _ItemRow _copyItem(_ItemRow r) => _ItemRow()
    ..productId = r.productId
    ..qtyC.text = r.qtyC.text
    ..discC.text = r.discC.text
    ..discQtyC.text = r.discQtyC.text
    ..priceC.text = r.priceC.text
    ..vatC.text = r.vatC.text
    ..legacyDisc = r.legacyDisc
    ..legacyDiscQty = r.legacyDiscQty;

  _BundleGroup _copyGroup(_BundleGroup g) => _BundleGroup(
        key: 'g${++_groupSeq}',
        bundleId: g.bundleId,
        name: g.name,
        lines: [for (final l in g.lines) _GroupLine(l.product, l.perPackage)],
        bundlePrice: g.bundlePrice,
        bundleCurrency: g.bundleCurrency,
        ratio: g.ratio,
      )
        ..count = g.count
        ..linesEdited = g.linesEdited
        ..overridePrice = g.overridePrice
        ..vat = g.vat
        ..priceC.text = g.priceC.text;

  /// Yeni opsiyon: [copy] ise aktif opsiyonun kopyasi, degilse bos.
  /// Ilk eklemede mevcut teklif A, yenisi B olur.
  void _addOption({required bool copy}) {
    if (_opts.length >= maxQuoteOptions) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      if (_opts.isEmpty) {
        _opts.add(_OptionDraft());
        _active = 0;
      }
      _stash();
      final src = _opts[_active];
      final d = _OptionDraft();
      if (copy) {
        d
          ..currency = src.currency
          ..fxText = src.fxText
          ..lines = [
            for (final e in src.lines)
              e is _ItemRow ? _copyItem(e) : _copyGroup(e as _BundleGroup),
          ]
          ..pay = src.pay
          ..installments = src.installments
          ..instText = src.instText
          ..firstDue = src.firstDue
          ..dueOverrides = Map.of(src.dueOverrides)
          ..amountOverrides = Map.of(src.amountOverrides)
          ..customText = src.customText
          ..customIncl = src.customIncl
          ..grand = src.grand
          ..fx = src.fx;
      } else {
        d.lines = [_ItemRow()];
      }
      _opts.add(d);
      _restore(_opts.length - 1);
    });
  }

  Future<void> _removeOption() async {
    final l = context.l10n;
    final label = optionDisplayLabel(_opts[_active].labelC.text, _active);
    final ok = await confirmAction(context,
        title: l.ordersOptionsRemoveTitle,
        message: l.ordersOptionsRemoveBody(label),
        confirmLabel: l.ordersOptionsRemove);
    if (!ok || !mounted) return;
    setState(() {
      final removed = _opts.removeAt(_active);
      // Widget'lar bu karede ayrilir; denetleyiciler sayfa kapaninca kapanir.
      _trash
        ..addAll(_lines)
        ..add(removed.labelC);
      _lines.clear();
      if (_opts.length == 1) {
        // Tek opsiyon kaldi: opsiyonsuz teklife doner.
        final only = _opts.removeAt(0);
        _opts.add(only);
        _restore(0);
        _opts.clear();
        _trash.add(only.labelC);
        _active = 0;
      } else {
        _restore(_active.clamp(0, _opts.length - 1));
      }
    });
  }

  void _setRecommended(bool v) => setState(() {
        for (final d in _opts) {
          d.recommended = false;
        }
        _opts[_active].recommended = v;
      });

  /// Partnerin yetkilileri. [pickFirst]: yeni secilen partnerde ilk kisi
  /// onerilir (kullanici "Belirtilmedi" secebilir). Duzenlemede kayittaki
  /// kisi korunur; listede yoksa belirtilmedi sayilir.
  Future<void> _loadContacts(String customerId,
      {bool pickFirst = false}) async {
    setState(() {
      _contactsLoading = true;
      _contactsError = null;
    });
    try {
      final c = await _repo.contacts(customerId);
      if (!mounted || _customerId != customerId) return;
      setState(() {
        _contacts = c;
        if (pickFirst && _contactId == null && c.isNotEmpty) {
          _contactId = '${c.first['id']}';
        } else if (_contactId != null &&
            !c.any((m) => '${m['id']}' == _contactId)) {
          _contactId = null;
        }
        _contactsLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _contactsLoading = false;
          _contactsError = apiErrorMessage(e);
        });
      }
    }
  }

  /// Vazgec/kapat: duzenlemede teklif detayina, yeni kayitta listeye.
  /// Kaydedilmemis degisiklik varsa once sorar.
  void _close() => UnsavedChangesGuard.leave(context,
      fallback: () =>
          _isEdit ? context.goOrderDetail(widget.id!) : context.goOrders());

  // ---------- partner / kişi ----------

  /// Partner yone uygun mu: Satış → müşteri, Alış → tedarikçi. Etiketsiz
  /// kayitlar iki yonde de kullanilabilir.
  static bool _partnerFits(Map<String, dynamic> m, String direction) {
    final isC = m['is_customer'] == true;
    final isS = m['is_supplier'] == true;
    if (!isC && !isS) return true;
    return direction == 'sale' ? isC : isS;
  }

  bool get _isPurchase => _direction == 'purchase';

  /// Yon yalniz yeni kayitta degisir (kayitli teklif alisa, alis teklife
  /// donmez). Alisa geciste kalemler kartin alis maliyetiyle fiyatlanir, paketler
  /// tekli kaleme acilir ve ozel toplam temizlenir (anlami degisir).
  void _setDirection(String v) {
    if (_direction == v || _isEdit) return;
    if (v == 'purchase' && _opts.isNotEmpty) {
      _snack(context.l10n.ordersOptionsSaleOnly);
      return;
    }
    if (v == 'purchase' &&
        _groups.any((g) => g.lines.any((l) => l.category != null))) {
      _snack(context.l10n.ordersFormPurchaseNoCategory);
      return;
    }
    setState(() {
      _direction = v;
      _partnerError = null;
      _customC.clear();
      _customIncl = true;
      if (v == 'purchase') {
        // Paketler alista yok: bilesenler tekli kalem olur (maliyetle).
        final rows = <_ItemRow>[];
        for (final g in _groups.toList()) {
          for (final l in g.lines) {
            rows.add(_ItemRow()
              ..productId = l.productId
              ..qtyC.text = numToInput(l.perPackage * g.count));
          }
          _lines.remove(g);
          _trash.add(g);
        }
        _lines.addAll(rows);
        for (final r in _items) {
          _setPurchaseDefaults(r);
        }
      }
      // Seçili partner yeni yöne uymuyorsa sıfırla.
      final m = _partner;
      if (m == null || !_partnerFits(m, v)) {
        _customerId = null;
        _customerName = '';
        _partner = null;
        _contacts = const [];
        _contactId = null;
        _contactsError = null;
      }
    });
  }

  Future<void> _onPartner(Map<String, dynamic> m) async {
    final id = '${m['id']}';
    if (id == _customerId) return;
    setState(() {
      _customerId = id;
      _customerName = (m['name'] ?? '').toString();
      _partner = m;
      _partnerError = null;
      _contacts = const [];
      _contactId = null;
    });
    await _loadContacts(id, pickFirst: true);
  }

  // ---------- para / kur ----------

  double get _fxRate {
    if (_currency == 'TRY') return 1;
    return double.tryParse(unformatInput(_fxC.text)) ?? 0;
  }

  Future<void> _pickOrderDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _orderDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _orderDate = d);
  }

  void _onCurrency(String c) {
    if (_isPurchase) return _onPurchaseCurrency(c);
    // Elle girilmiş paket fiyatları yeni para birimine taşınır (TRY üzerinden).
    final overridesTry = {
      for (final g in _groups)
        if (g.overridePrice != null) g: g.overridePrice! * _fxRate,
    };
    setState(() {
      _currency = c;
      if (_currency == 'TRY') {
        _fxC.text = '';
      } else {
        final r = _rates[_currency] ?? 0;
        if (r > 0) _fxC.text = numToInput(double.parse(r.toStringAsFixed(4)));
      }
      overridesTry.forEach((g, v) {
        final fx = _fxRate;
        final conv = fx > 0 ? _r2(v / fx) : g.overridePrice!;
        g.overridePrice = conv;
        g.priceC.text = numToInput(g.vat == VatMode.incl
            ? vatInclusive(conv, _groupVatRate(g))
            : conv);
      });
    });
  }

  /// Alista para birimi degisince yazili birim fiyatlar, eski satir
  /// iskontolari ve fatura toplami yeni para birimine cevrilir (TRY uzerinden;
  /// kur yoksa tutar korunur). Satis fiyatina hic bakilmaz.
  void _onPurchaseCurrency(String c) {
    final from = _fxRate;
    setState(() {
      _currency = c;
      if (_currency == 'TRY') {
        _fxC.text = '';
      } else {
        final r = _rates[_currency] ?? 0;
        if (r > 0) _fxC.text = numToInput(double.parse(r.toStringAsFixed(4)));
      }
      final to = _fxRate;
      for (final r in _items) {
        if (r.priceC.text.trim().isNotEmpty) {
          r.priceC.text = numToInput(convertAmount(r.price, from, to));
        }
        r.legacyDisc = convertAmount(r.legacyDisc, from, to);
      }
      final inv = _customTotal;
      if (inv != null) _customC.text = numToInput(convertAmount(inv, from, to));
    });
  }

  /// Alis kaleminin varsayilanlari: birim fiyat = kartin alis maliyeti (form
  /// para biriminde), KDV = urunun orani. Eski satir iskontosu urun degisince
  /// gecersizdir.
  void _setPurchaseDefaults(_ItemRow row) {
    final prod = _product(row);
    final cost =
        purchaseUnitCost(prod, rateToTry: _rateToTry, formRate: _fxRate);
    row.priceC.text = cost > 0 ? numToInput(cost) : '';
    row.vatC.text = numToInput(parseNum(prod['tax_rate']) ?? 0);
    row.legacyDisc = 0;
    row.legacyDiscQty = null;
  }

  // ---------- ürün / hesap ----------

  Map<String, dynamic> _product(_ItemRow row) =>
      _products.firstWhere((e) => e['id'].toString() == row.productId,
          orElse: () => const {});

  /// 1 birim [cur] = ? TRY. TRY için 1, döviz için güncel kur.
  double _rateToTry(String cur) {
    final c = cur.trim().toUpperCase();
    if (c.isEmpty || c == 'TRY') return 1;
    return _rates[c] ?? 0;
  }

  /// Ürün para birimindeki [raw] tutarı formda seçili para birimine çevirir.
  /// Ürün $10 (USD) ve form TRY ise → 342,50 TRY; ürün 342,50 TRY ve form
  /// USD ise → 10 USD. Kur yoksa ham tutara düşer.
  double _prodToForm(_ItemRow row, double raw) {
    if (raw == 0) return 0;
    final prodRate =
        _rateToTry((_product(row)['currency'] ?? 'TRY').toString()); // ürün→TRY
    final formRate = _fxRate; // form→TRY (TRY için 1, döviz için _fxC)
    if (prodRate <= 0 || formRate <= 0) return raw;
    return raw * prodRate / formRate;
  }

  /// Ürünün liste (kademesiz) birim satış fiyatı, form para biriminde.
  double _listUnit(_ItemRow row) =>
      _prodToForm(row, parseNum(_product(row)['price']) ?? 0);

  /// Satırın birim fiyatı: miktar bir kademeye ulaştıysa kademe fiyatı,
  /// yoksa liste fiyatı (form para biriminde, KDV hariç).
  double _unit(_ItemRow row) {
    // Alis: kalemin kendi fiyati (satis fiyati/kademe yok).
    if (_isPurchase) return row.price;
    final tier = _tierOf(row);
    return tier == null ? _listUnit(row) : _prodToForm(row, tier.unitPrice);
  }

  double _taxRate(_ItemRow row) =>
      _isPurchase ? row.vat : parseNum(_product(row)['tax_rate']) ?? 0;

  /// Urunun kademeleri (miktar esigine gore birim fiyat).
  List<PriceTier> _tiers(_ItemRow row) =>
      _isPurchase ? const [] : parsePriceTiers(_product(row)['price_tiers']);

  /// Satirda gecerli kademe (yoksa null).
  PriceTier? _tierOf(_ItemRow row) => activeTier(_tiers(row), row.qty);

  /// Urunun kampanya iskontosu: kademe fiyati uygulanan satirda yok
  /// (cifte indirim olmaz; API tier_logic.go ile ayni kural).
  double _campaign(_ItemRow row) => _isPurchase || _tierOf(row) != null
      ? 0
      : parseNum(_product(row)['discount_rate']) ?? 0;
  double _discountedUnit(_ItemRow row) =>
      _unit(row) * (1 - _campaign(row) / 100);

  /// Satır matrahı (KDV hariç): kampanyalı birim × (miktar - iskontolu adet × satır iskonto %).
  /// İskontolu adet boşsa tüm miktardır: birim × miktar × (1 - iskonto %).
  double _base(_ItemRow row) => _isPurchase
      ? purchaseLineBase(
          quantity: row.qty, unitPrice: row.price, discount: row.legacyDisc)
      : _discountedUnit(row) * (row.qty - row.discQty * row.lineDisc / 100);
  double _tax(_ItemRow row) => _base(row) * _taxRate(row) / 100;

  /// Genel iskonto ONCESI matrah toplami (satir iskontolari dusulmus).
  double get _grossSubtotal =>
      _items.fold(0.0, (s, it) => s + _base(it)) +
      _groups.fold(0.0, (s, g) => s + _groupBase(g));

  /// Kalemler gonderim sirasiyla (tekliler, sonra paket bilesenleri): matrah,
  /// KDV, miktar ve urun. Genel iskonto bu sirayla dagitilir (API ile ayni).
  List<({DiscLine line, double qty, Map<String, dynamic> product})>
      get _calcLines {
    final out = <({DiscLine line, double qty, Map<String, dynamic> product})>[];
    for (final e in _ordered) {
      if (e is _ItemRow) {
        out.add((
          line: DiscLine(_base(e), _taxRate(e)),
          qty: e.qty,
          product: _product(e)
        ));
      } else if (e is _BundleGroup) {
        final a = _groupAlloc(e);
        for (var i = 0; i < e.lines.length; i++) {
          out.add((
            line: DiscLine(_groupLineBase(e, i, a), _lineTaxRate(e.lines[i])),
            qty: e.lines[i].perPackage * e.count,
            product: e.lines[i].product,
          ));
        }
      }
    }
    return out;
  }

  /// Ozel toplam alanindaki tutar (bos/gecersiz = null).
  double? get _customTotal {
    final t = _customC.text.trim();
    return t.isEmpty ? null : double.tryParse(unformatInput(t));
  }

  /// Ozel toplamin onizlemesi (API kaynak dogrudur, ayni kural).
  CustomTotalResult _customFor(List<DiscLine> lines) {
    final t = _customTotal;
    if (t == null) return const CustomTotalResult();
    // Alista fatura toplami hesaplanandan buyuk olabilir (fatura farki).
    return allocateGeneralDiscount(lines, t, _isPurchase || _customIncl,
        allowSurcharge: _isPurchase);
  }

  CustomTotalResult get _custom =>
      _customFor([for (final c in _calcLines) c.line]);

  /// Ozel toplam yokken (ya da gecersizken) hesaplanan toplam: KDV dahil/haric.
  double get _calculatedTotal => _customIncl || _isPurchase
      ? _grossSubtotal +
          _items.fold(0.0, (s, it) => s + _tax(it)) +
          _groups.fold(0.0, (s, g) => s + _groupTax(g))
      : _grossSubtotal;

  /// Genel iskonto (KDV haric); gecersiz ozel toplamda 0.
  double get _discount => _custom.issue == null ? _custom.discount : 0;

  /// Genel iskonto sonrasi matrah ve KDV (API: subtotal, tax_total).
  ({double net, double tax}) get _netTotals {
    final calc = _calcLines;
    final r = _customFor([for (final c in calc) c.line]);
    final sh = r.issue == null ? r.shares : null;
    var net = 0.0, tax = 0.0;
    for (var i = 0; i < calc.length; i++) {
      final b = calc[i].line.base - (sh == null ? 0 : sh[i]);
      net += b;
      tax += b * calc[i].line.taxRate / 100;
    }
    return (net: net, tax: tax);
  }

  double get _subtotal => _netTotals.net;
  double get _taxTotal => _netTotals.tax;
  double get _grand {
    final t = _netTotals;
    return t.net + t.tax;
  }

  /// Genel iskonto sonrasi birim net fiyati maliyetin altina dusen kalemler.
  List<String> get _belowCostNames {
    if (_isPurchase) return const []; // marj uyarisi yalniz satista
    final calc = _calcLines;
    final r = _customFor([for (final c in calc) c.line]);
    if (r.issue != null || r.shares == null) return const [];
    final rates = {..._rates, _currency: _fxRate};
    final units = <double>[];
    final costs = <double?>[];
    for (var i = 0; i < calc.length; i++) {
      final c = calc[i];
      units.add(c.qty > 0 ? (c.line.base - r.shares![i]) / c.qty : 0);
      costs.add(breakEvenUnitPrice(
        cost: parseNum(c.product['cost']) ?? 0,
        costCurrency: (c.product['cost_currency'] ?? 'TRY').toString(),
        priceCurrency: _currency,
        rates: rates,
      ));
    }
    return [
      for (final i in belowCostLines(units, costs))
        (calc[i].product['name'] ?? '').toString(),
    ];
  }

  void _pickProduct(_ItemRow row, String? id) => setState(() {
        row.productId = id;
        if (_isPurchase) _setPurchaseDefaults(row);
      });

  // ---------- paket ----------

  double _r2(double v) => (v * 100).roundToDouble() / 100;

  /// [amount] ([cur] cinsinden) → form para birimi. Kur yoksa ham tutar.
  double _conv(double amount, String cur) {
    if (amount == 0) return 0;
    final src = _rateToTry(cur);
    final dst = _fxRate;
    if (src <= 0 || dst <= 0) return amount;
    return amount * src / dst;
  }

  /// Bileşenin liste birim fiyatı (form para biriminde). Paket fiyatı
  /// kampanyaların yerine geçtiğinden ürünün discount_rate'i uygulanmaz.
  double _lineUnit(_GroupLine l) => _conv(parseNum(l.product['price']) ?? 0,
      (l.product['currency'] ?? 'TRY').toString());
  double _lineTaxRate(_GroupLine l) => parseNum(l.product['tax_rate']) ?? 0;

  /// Paket başına liste toplamı.
  double _groupList(_BundleGroup g) =>
      g.lines.fold(0.0, (s, l) => s + _lineUnit(l) * l.perPackage);

  /// Paket başına fiyat (KDV hariç, form para biriminde, kuruşa yuvarlı —
  /// sunucuya giden package_price ile aynı).
  double _groupPrice(_BundleGroup g) {
    if (g.overridePrice != null) return _r2(g.overridePrice!);
    if (g.linesEdited && g.ratio != null) return _r2(_groupList(g) * g.ratio!);
    return _r2(_conv(g.bundlePrice, g.bundleCurrency));
  }

  /// Sunucudaki dağıtımın önizlemesi: kalem başına (birim fiyat, iskonto).
  List<({double unitPrice, double discount})> _groupAlloc(_BundleGroup g) =>
      allocateBundle(
        [
          for (final l in g.lines)
            (qty: l.perPackage * g.count, unitPrice: _lineUnit(l))
        ],
        _groupPrice(g) * g.count,
      );

  double _groupLineBase(_BundleGroup g, int i,
          List<({double unitPrice, double discount})> a) =>
      g.lines[i].perPackage * g.count * a[i].unitPrice - a[i].discount;

  double _groupBase(_BundleGroup g) {
    final a = _groupAlloc(g);
    var s = 0.0;
    for (var i = 0; i < g.lines.length; i++) {
      s += _groupLineBase(g, i, a);
    }
    return s;
  }

  double _groupTax(_BundleGroup g) {
    final a = _groupAlloc(g);
    var s = 0.0;
    for (var i = 0; i < g.lines.length; i++) {
      s += _groupLineBase(g, i, a) * _lineTaxRate(g.lines[i]) / 100;
    }
    return s;
  }

  /// Seçicilerden gelen ürünler kalem dropdown'ında da bulunsun (limit 200 dışı olabilir).
  void _ensureProducts(Iterable<Map<String, dynamic>> ps) {
    final have = {for (final p in _products) '${p['id']}'};
    final missing = [
      for (final p in ps)
        if (categoryOf(p) == null && !have.contains('${p['id']}')) p,
    ];
    if (missing.isNotEmpty) _products = [..._products, ...missing];
  }

  Future<void> _addBundle() async {
    final b = await showBundlePicker(context);
    if (b == null || !mounted) return;
    final lines = [
      for (final l in bundleLinesOf(b)) _GroupLine(l.product, l.quantity)
    ];
    if (lines.isEmpty) return _snack(context.l10n.ordersFormBundleEmpty);

    // İndirim oranı TRY bazında: bileşenler değişirse yeni liste toplamına uygulanır.
    final price = parseNum(b['price']) ?? 0;
    final cur = (b['currency'] ?? 'TRY').toString();
    double tryOf(double v, String c) =>
        _rateToTry(c) > 0 ? v * _rateToTry(c) : v;
    final listTry = lines.fold(
      0.0,
      (s, l) =>
          s +
          tryOf(parseNum(l.product['price']) ?? 0,
                  (l.product['currency'] ?? 'TRY').toString()) *
              l.perPackage,
    );

    _ensureProducts(lines.map((l) => l.product));
    setState(() {
      // Boş açılış satırlarını paketle değiştir (kayıtta zaten yok sayılıyorlar).
      for (final e in _items.where((it) => it.productId == null).toList()) {
        _lines.remove(e);
        e.dispose();
      }
      _lines.add(_BundleGroup(
        key: 'g${++_groupSeq}',
        bundleId: '${b['id']}',
        name: (b['name'] ?? 'Paket').toString(),
        lines: lines,
        bundlePrice: price,
        bundleCurrency: cur,
        ratio: listTry > 0 ? tryOf(price, cur) / listTry : null,
      ));
    });
  }

  Future<void> _groupAddProducts(_BundleGroup g) async {
    final picked = await showProductPicker(context,
        existingIds: {for (final l in g.lines) l.productId},
        customerId: _customerId,
        direction: _direction);
    if (picked == null || picked.isEmpty || !mounted) return;
    _ensureProducts(picked);
    setState(() {
      g.lines.addAll(picked.map((m) => _GroupLine(m, 1)));
      g.linesEdited = true;
    });
  }

  /// Pakete kategori kalemi ekler (yalniz satista): urun teslimatta secilir.
  Future<void> _groupAddCategories(_BundleGroup g) async {
    final picked = await showCategoryPicker(context, existing: {
      for (final l in g.lines)
        if (l.category != null) l.category!,
    });
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      g.lines.addAll(picked.map((m) => _GroupLine(m, 1)));
      g.linesEdited = true;
    });
  }

  void _groupSetLineQty(_BundleGroup g, _GroupLine l, double v) => setState(() {
        l.perPackage = v;
        g.linesEdited = true;
      });

  void _groupRemoveLine(_BundleGroup g, _GroupLine l) => setState(() {
        g.lines.remove(l);
        g.linesEdited = true;
      });

  void _groupSetPrice(_BundleGroup g, String text) => setState(() {
        final t = text.trim();
        final v = double.tryParse(unformatInput(t)) ?? 0;
        // KDV dahil yazildiysa paketin agirlikli KDV oraniyla hariçe cevrilir.
        g.overridePrice = t.isEmpty
            ? null
            : (g.vat == VatMode.incl ? vatExclusive(v, _groupVatRate(g)) : v);
      });

  /// Paketin efektif KDV orani: bilesen liste tutarlariyla agirlikli ortalama
  /// (sunucu paket fiyatini kalemlere bu oranla dagittigi icin birebir tutar).
  double _groupVatRate(_BundleGroup g) {
    var w = 0.0, wt = 0.0;
    for (final l in g.lines) {
      final v = _lineUnit(l) * l.perPackage;
      w += v;
      wt += v * _lineTaxRate(l);
    }
    if (w > 0) return wt / w;
    return g.lines.isEmpty
        ? 0
        : g.lines.fold(0.0, (s, l) => s + _lineTaxRate(l)) / g.lines.length;
  }

  /// KDV modunu degistir: elle girilmis tutar ayni fiyati gosterecek sekilde cevrilir.
  void _groupSetVat(_BundleGroup g, VatMode m) => setState(() {
        g.vat = m;
        if (g.overridePrice != null) {
          g.priceC.text = numToInput(m == VatMode.incl
              ? vatInclusive(g.overridePrice!, _groupVatRate(g))
              : g.overridePrice!);
        }
      });

  void _groupResetPrice(_BundleGroup g) => setState(() {
        g.overridePrice = null;
        g.priceC.clear();
      });

  /// Paketi çöz: bileşenler normal satırlara döner; satır iskontosu paket
  /// fiyatını koruyacak şekilde hesaplanır (kampanya dahil).
  void _dissolveGroup(_BundleGroup g) {
    if (g.lines.any((l) => l.category != null)) {
      return _snack(context.l10n.ordersFormCannotDissolve);
    }
    final a = _groupAlloc(g);
    final rows = <_ItemRow>[];
    for (var i = 0; i < g.lines.length; i++) {
      final l = g.lines[i];
      final q = l.perPackage * g.count;
      final row = _ItemRow()
        ..productId = l.productId
        ..qtyC.text = numToInput(q);
      final gross = _discountedUnit(row) * q;
      final base = _groupLineBase(g, i, a);
      if (gross > 0) {
        final pct = (1 - base / gross) * 100;
        if (pct.abs() >= 0.0001) {
          row.discC.text = numToInput(double.parse(pct.toStringAsFixed(4)));
        }
      }
      rows.add(row);
    }
    setState(() {
      final at = _lines.indexOf(g);
      _lines.replaceRange(at, at + 1, rows);
      g.dispose();
    });
    _snack(context.l10n.ordersFormDissolved);
  }

  Future<double?> _askNumber(String title, double current,
      {String? suffix}) async {
    final cur = numToInput(current);
    final c = TextEditingController(text: cur)
      ..selection = TextSelection(baseOffset: 0, extentOffset: cur.length);
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
          ],
          decoration: InputDecoration(
              labelText: context.l10n.ordersQuantity, suffixText: suffix),
          onSubmitted: (_) => Navigator.pop(ctx, parseNum(c.text)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.l10n.commonCancelForm)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, parseNum(c.text)),
              child: Text(context.l10n.ordersFormOk)),
        ],
      ),
    );
    c.dispose();
    return (v != null && v > 0) ? v : null;
  }

  // ---------- ödeme planı ----------

  PaymentPlan get _paymentPlan => PaymentPlan(
        mode: _pay == 'vadeli' ? PayMode.installments : PayMode.single,
        orderDate: _orderDate,
        total: _grand,
        count: _installments,
        firstDue: _firstDue,
        dueOverrides: _dueOverrides,
        amountOverrides: _amountOverrides,
      );

  List<PlanEntry> get _plan => _paymentPlan.entries;

  /// Kayitli taksitleri forma yukler: tarihler ve (esit dagilimdan farkliysa)
  /// tutarlar korunur.
  void _applyInstallments(List<Map<String, dynamic>> insts) {
    insts.sort(
        (a, b) => (parseNum(a['seq']) ?? 0).compareTo(parseNum(b['seq']) ?? 0));
    final dues = [
      for (final t in insts) DateTime.tryParse('${t['due_date']}')?.toUtc()
    ];
    if (insts.isEmpty || dues.any((d) => d == null)) return;
    _pay = insts.length > 1 ? 'vadeli' : 'tek';
    if (insts.length > 1) {
      _installments = insts.length;
      _instC.text = '${insts.length}';
    }
    final first =
        DateTime(dues.first!.year, dues.first!.month, dues.first!.day);
    _firstDue = first;
    _dueOverrides.clear();
    _amountOverrides.clear();
    for (var i = 1; i < dues.length; i++) {
      final d = DateTime(dues[i]!.year, dues[i]!.month, dues[i]!.day);
      if (d != PaymentPlan.addMonths(first, i)) _dueOverrides[i] = d;
    }
    // Esit dagilimdan farkli tutarlar elle girilmis sayilir.
    final total = insts.fold(0.0, (s, t) => s + (parseNum(t['amount']) ?? 0));
    final even = PaymentPlan(
      mode: insts.length > 1 ? PayMode.installments : PayMode.single,
      orderDate: _orderDate,
      total: total,
      count: insts.length,
      firstDue: first,
    ).entries;
    for (var i = 0; i < insts.length && insts.length > 1; i++) {
      final amt = parseNum(insts[i]['amount']) ?? 0;
      if ((amt - even[i].amount).abs() >= 0.005) {
        for (var j = 0; j < insts.length; j++) {
          _amountOverrides[j] = parseNum(insts[j]['amount']) ?? 0;
        }
        break;
      }
    }
  }

  bool get _planEdited =>
      _dueOverrides.isNotEmpty || _amountOverrides.isNotEmpty;

  /// Plan yeniden olusturulacaksa (mod, taksit sayisi, ilk vade, sifirla)
  /// elle girilen tarih/tutarlar kaybolur: once sorulur. Elle degisiklik
  /// yoksa sormadan true.
  Future<bool> _confirmRegenerate({bool datesOnly = false}) async {
    final edited = datesOnly ? _dueOverrides.isNotEmpty : _planEdited;
    if (!edited) return true;
    final l = context.l10n;
    return confirmAction(context,
        title: l.ordersFormRegenerateTitle,
        message: l.ordersFormRegenerateBody,
        confirmLabel: l.ordersFormRegenerateConfirm);
  }

  /// Takvimin yapisi degisince (mod/taksit sayisi) elle girilenler sifirlanir.
  void _resetPlanEdits({bool firstDue = false}) {
    _dueOverrides.clear();
    _amountOverrides.clear();
    if (firstDue) _firstDue = null;
  }

  Future<DateTime?> _pickDay(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );

  // ---------- ürün ekleme: arama + barkod ----------

  /// Ürünleri tekli kalem olarak ekler: önce boş satırları doldurur, ürün
  /// zaten tekli bir satırdaysa miktarını 1 artırır, yoksa yeni satır açar.
  void _addProductRows(Iterable<Map<String, dynamic>> picked) {
    _ensureProducts(picked);
    setState(() {
      for (final m in picked) {
        final id = '${m['id']}';
        final same = _items.where((it) => it.productId == id).toList();
        if (same.isNotEmpty) {
          final row = same.first;
          row.qtyC.text = numToInput(row.qty + 1);
          continue;
        }
        final empty = _items.where((it) => it.productId == null).toList();
        final row = empty.isNotEmpty ? empty.first : _ItemRow();
        if (empty.isEmpty) _lines.add(row);
        row.productId = id;
        if (_isPurchase) _setPurchaseDefaults(row);
      }
    });
  }

  /// "Ürün ekle": aramalı (ad / stok kodu / barkod) ve kamerayla barkod
  /// okutmalı çoklu seçici.
  Future<void> _pickProducts() async {
    final picked = await showProductPicker(context,
        customerId: _customerId, direction: _direction);
    if (picked == null || picked.isEmpty || !mounted) return;
    _addProductRows(picked);
  }

  /// Satırdaki ürünü aramalı seçiciyle değiştirir.
  Future<void> _changeRowProduct(_ItemRow row) async {
    final picked = await showProductPicker(context,
        single: true,
        title: context.l10n.ordersFormPickProduct,
        customerId: _customerId,
        direction: _direction);
    if (picked == null || picked.isEmpty || !mounted) return;
    _ensureProducts(picked);
    _pickProduct(row, '${picked.first['id']}');
  }

  /// Kamerayla barkod okut; ürün sunucuda aranır (200'lük liste sınırı yok).
  Future<void> _scanBarcode() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.isEmpty || !mounted) return;
    var match = _products.firstWhere(
      (p) => sameBarcode(p['barcode'], code),
      orElse: () => const {},
    );
    if (match.isEmpty) {
      try {
        match = await _repo.productByBarcode(code) ?? const {};
      } catch (e) {
        if (mounted) _snack(apiErrorMessage(e));
        return;
      }
    }
    if (!mounted) return;
    if (match.isEmpty) {
      return _snack(
          context.l10n.ordersFormBarcodeNoMatch(productBarcodeOf(code)));
    }
    _addProductRows([match]);
    _snack(context.l10n.ordersFormProductAdded('${match['name']}'));
  }

  // ---------- kaydet ----------

  final _barKey = GlobalKey();

  /// Form ici bildirim: sabit alt cubugun (Kaydet) USTUNDE yuzer, dugmeyi
  /// ortmez. Cubuk yoksa (yukleme) normal SnackBar.
  SnackBar _bar(String m, {SnackBarAction? action}) {
    final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
    final h = box != null && box.hasSize ? box.size.height : null;
    return SnackBar(
      content: Text(m),
      action: action,
      behavior: h == null ? null : SnackBarBehavior.floating,
      margin: h == null ? null : EdgeInsets.fromLTRB(16, 0, 16, h + 8),
    );
  }

  void _snack(String m) {
    final s = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    s.showSnackBar(_bar(m));
  }

  /// Sayfadan cikarken (kayit sonrasi) gosterilen bildirim: hedef sayfada
  /// gorunur, form cubuguna gore konumlanmaz.
  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  String _iso(DateTime d) =>
      '${d.toIso8601String().split('T').first}T00:00:00Z';

  /// Hatali alana kaydirir.
  void _scrollTo(GlobalKey k) {
    final c = k.currentContext;
    if (c != null) {
      Scrollable.ensureVisible(c,
          duration: const Duration(milliseconds: 300), alignment: .1);
    }
  }

  Future<void> _submit() async {
    final l = context.l10n;
    if (_customerId == null) {
      setState(() => _partnerError = _direction == 'purchase'
          ? l.ordersFormPickSupplier
          : l.ordersFormPickCustomer);
      _snack(l.ordersFormMissingFields);
      return _scrollTo(_partnerKey);
    }
    // Opsiyonlu teklif: her opsiyon sirayla acilip dogrulanir; hatada o
    // opsiyonda kalinir.
    final parts = <Map<String, dynamic>>[];
    if (_opts.isEmpty) {
      final b = _optionBody();
      if (b == null) return;
      parts.add(b);
    } else {
      final start = _active;
      for (var i = 0; i < _opts.length; i++) {
        if (i != _active) {
          setState(() {
            _stash();
            _restore(i);
          });
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return;
        }
        final b = _optionBody();
        if (b == null) return;
        parts.add({
          'label': _opts[i].labelC.text.trim(),
          'is_recommended': _opts[i].recommended,
          ...b,
        });
      }
      if (_active != start) {
        setState(() {
          _stash();
          _restore(start);
        });
      }
    }

    final body = <String, dynamic>{
      'customer_id': _customerId,
      'direction': _direction,
      'order_date': _iso(_orderDate),
      'status': _status,
      'contract_template_id': _direction == 'sale' ? _contractId : null,
      if (_opts.isEmpty)
        ...parts.first
      else ...{
        // Opsiyonlarin her biri kendi ozel toplamini tasir.
        'custom_total': null,
        'options': parts,
      },
    };
    // Duzenlemede bos birakilan kisi/aciklama temizlensin diye null gider.
    putValue(body, 'contact_id', _contactId, editing: _isEdit);
    putText(body, 'notes', _noteOpen ? _notes.text : '', editing: _isEdit);

    setState(() => _submitting = true);
    try {
      if (_isEdit) {
        await _repo.update(widget.id!, body);
        if (!mounted) return;
        setState(() => _saved = true);
        _toast(l.ordersFormOfferUpdated);
        context.goOrderDetail(widget.id!);
      } else {
        final created = await _repo.create(body);
        if (!mounted) return;
        setState(() => _saved = true);
        // Yeni teklifin detayina: kullanici oradan imzaya gonderebilir.
        _toast(_direction == 'purchase'
            ? l.ordersFormOrderCreated
            : l.ordersFormOfferCreated);
        final id = '${created['id'] ?? ''}';
        id.isEmpty ? context.goOrders() : context.goOrderDetail(id);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        if (isNoCreditsError(e)) {
          // Hak bitti: paket sayfasi push ile acilir, form korunur.
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(_bar(apiErrorMessage(e),
                action: SnackBarAction(
                    label: l.settingsCreditsBuyCta,
                    onPressed: () => context.pushCredits())));
        } else {
          _snack(apiErrorMessage(e));
        }
      }
    }
  }

  /// Aktif opsiyonu dogrular ve govdesini kurar (para birimi, kalemler,
  /// paketler, taksitler). Hatada mesaj gosterip ilgili alana kaydirir, null doner.
  Map<String, dynamic>? _optionBody() {
    final l = context.l10n;
    final formOk = _formKey.currentState?.validate() ?? true;
    if (!formOk) {
      _snack(l.ordersFormInvalidFields);
      if (_custom.issue != null) {
        _scrollTo(_customKey);
        return null;
      }
      if (_currency != 'TRY' && _fxRate <= 0) {
        _scrollTo(_fxKey);
        return null;
      }
      for (final it in _items) {
        if (_lineError(it)) {
          _scrollTo(it.cardKey);
          return null;
        }
      }
      return null;
    }
    bool validItem(_ItemRow it) => it.qty > 0 && it.productId != null;
    final groups =
        _groups.where((g) => g.lines.isNotEmpty && g.count > 0).toList();
    if (!_items.any(validItem) && groups.isEmpty) {
      _snack(l.ordersFormNoLines);
      _scrollTo(_productsKey);
      return null;
    }
    if (_currency != 'TRY' && _fxRate <= 0) {
      _snack(l.ordersFormEnterRate);
      _scrollTo(_fxKey);
      return null;
    }
    if (_groups.any((g) => g.lines.isEmpty)) {
      _snack(l.ordersFormRemoveEmptyBundle);
      _scrollTo(_productsKey);
      return null;
    }
    final custom = _custom;
    if (custom.issue != null) {
      _snack(_customIssueText(custom.issue!));
      _scrollTo(_customKey);
      return null;
    }
    final planErr = _paymentPlan.error;
    if (planErr != null) {
      _snack(planErr);
      _scrollTo(_planKey);
      return null;
    }
    return {
      'currency': _currency,
      if (_currency != 'TRY') 'fx_rate_to_try': _fxRate,
      // Kalemler gösterim sırasıyla (tekliler, sonra paketler); paket
      // bileşenleri group_key ile bağlanır.
      'items': [
        for (final e in _ordered)
          if (e is _ItemRow && validItem(e) && _isPurchase)
            purchaseItemBody(
              productId: e.productId!,
              name: (_product(e)['name'] ?? '').toString(),
              quantity: e.qty,
              unitPrice: e.price,
              taxRate: e.vat,
              discount: e.legacyDisc,
              discountQty: e.legacyDiscQty,
            )
          else if (e is _ItemRow && validItem(e))
            {
              'product_id': e.productId,
              'name_snapshot': (_product(e)['name'] ?? '').toString(),
              'quantity': e.qty,
              'unit_price': _unit(e),
              // Kampanya + satır iskontosu mutlak indirim olarak katlanır:
              // base = qty*unit_price - discount  (backend ile birebir).
              'discount': double.parse(
                  (e.qty * _unit(e) - _base(e)).toStringAsFixed(2)),
              if (e.partialDisc) 'discount_qty': e.discQty,
              'tax_rate': _taxRate(e),
            }
          else if (e is _BundleGroup && groups.contains(e))
            for (final l in e.lines)
              {
                if (l.category != null)
                  'category': l.category
                else
                  'product_id': l.productId,
                'name_snapshot': l.name,
                'quantity': l.perPackage * e.count,
                // Liste fiyatı; paket fiyatını kalemlere sunucu dağıtır.
                'unit_price': _lineUnit(l),
                'tax_rate': _lineTaxRate(l),
                'group_key': e.key,
              },
      ],
      if (groups.isNotEmpty)
        'groups': [
          for (final g in groups)
            {
              'key': g.key,
              if (g.bundleId != null) 'bundle_id': g.bundleId,
              'name_snapshot': g.name,
              'quantity': g.count,
              'package_price': _groupPrice(g),
            },
        ],
      // Ozel toplam: null = yok (anahtar her zaman gider; API eski istemciyi
      // anahtarin yoklugundan tanir).
      'custom_total': _customTotal,
      // Alista fatura toplami her zaman KDV dahil.
      'custom_total_includes_vat': _isPurchase || _customIncl,
      // Ekranda gorunen takvim neyse o kaydedilir (tek cekim dahil).
      'installments': [
        for (final p in _plan)
          {'seq': p.no, 'due_date': _iso(p.due), 'amount': p.amount},
      ],
    };
  }

  // ---------- build ----------

  /// Satirin alanlarindan biri gecersiz mi (kaydirma hedefi icin).
  bool _lineError(_ItemRow it) => _isPurchase
      ? amountText(it.qtyC.text) != null ||
          amountText(it.priceC.text) != null ||
          percentText(it.vatC.text, required: true) != null
      : percentText(it.discC.text) != null ||
          amountText(it.qtyC.text) != null ||
          amountText(it.discQtyC.text) != null;

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_loadError != null) {
      // Taslak yuklenemezse form acilmaz (bos form taslagin ustune yazabilir).
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: HanioError(message: _loadError, onRetry: _load),
      );
    } else {
      body = UnsavedChangesGuard(
        dirty: _dirty,
        child: Form(
          key: _formKey,
          child: Column(children: [
            if (wide) _webHeader(context),
            Expanded(child: _formList(context)),
            _footer(context),
          ]),
        ),
      );
    }
    return wide ? body : Scaffold(body: body);
  }

  Widget _webHeader(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(children: [
        Text(
            _isEdit
                ? context.l10n.ordersFormEditTitle
                : (_direction == 'purchase'
                    ? context.l10n.ordersFormNewPurchaseTitle
                    : context.l10n.ordersFormNewSaleTitle),
            style: context.type.kpi),
        const Spacer(),
        IconButton(
            tooltip: context.l10n.commonCancelForm,
            icon: Icon(Icons.close, color: p.ink3),
            onPressed: _close),
      ]),
    );
  }

  Widget _footer(BuildContext context) {
    return HanioBottomBar(
      key: _barKey,
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.ordersGrandTotal, style: context.type.caption),
            Text(money(_grand, currency: _currency), style: context.type.kpi),
          ]),
        ),
        TextButton(
            onPressed: _submitting ? null : _close,
            child: Text(context.l10n.commonCancelForm)),
        const SizedBox(width: 6),
        HanioButton(context.l10n.commonSave,
            loading: _submitting, onPressed: _submit),
      ]),
    );
  }

  // ---------- form gövdesi ----------

  Widget _formList(BuildContext context) {
    final l = context.l10n;
    return ListView(
      // Alt bosluk HanioBottomBar'da (hub dahil) birakilir.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // İşlem türü: Satış / Alış
                  Row(children: [
                    _dirButton(
                        icon: Icons.trending_up,
                        label: l.ordersDirectionSale,
                        value: 'sale'),
                    const SizedBox(width: 8),
                    _dirButton(
                        icon: Icons.trending_down,
                        label: l.ordersDirectionPurchase,
                        value: 'purchase'),
                  ]),
                  const SizedBox(height: 14),

                  // Partner
                  KeyedSubtree(
                    key: _partnerKey,
                    child: _labeled(
                        _direction == 'purchase'
                            ? l.ordersFormSupplier
                            : l.ordersCustomer,
                        _partnerField()),
                  ),
                  const SizedBox(height: 12),

                  // Yetkili kişi
                  _labeled(l.ordersFormContact, _contactField()),
                  const SizedBox(height: 12),

                  // Tarih
                  _labeled(l.ordersFormDate, _dateField()),
                  const SizedBox(height: 18),

                  // Opsiyonlar (yalniz satis teklifi)
                  if (_direction == 'sale') ...[
                    _optionsSection(),
                    const SizedBox(height: 14),
                  ],

                  // Ürünler başlığı + döviz seçimi
                  Row(children: [
                    Expanded(child: _sectionLabel(l.ordersFormProducts)),
                    _curButton('TRY'),
                    const SizedBox(width: 6),
                    _curButton('USD'),
                    const SizedBox(width: 6),
                    _curButton('EUR'),
                  ]),

                  // Kur alanı (yalnız döviz seçiliyse)
                  if (_currency != 'TRY') ...[
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: _fxKey,
                      child: _labeled(
                          l.ordersFormRateLabel(_currency),
                          _numField(_fxC, l.ordersFormRate,
                              validator: (v) =>
                                  _currency == 'TRY' || (parseNum(v) ?? 0) > 0
                                      ? null
                                      : l.ordersFormEnterRate)),
                    ),
                    if (_fxRate > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                            l.ordersFormTryEquivalent(
                                money(_grand * _fxRate, currency: 'TRY')),
                            style: context.type.caption),
                      ),
                  ],
                  SizedBox(key: _productsKey, height: 12),

                  if (_lines.isEmpty) _emptyProducts(),
                  // ObjectKey: satır eklenip/çıkınca dropdown durumları yanlış kalemde kalmasın.
                  for (final e in _ordered)
                    KeyedSubtree(
                      key: ObjectKey(e),
                      child: e is _BundleGroup
                          ? _groupCard(e)
                          : _itemCard(e as _ItemRow),
                    ),
                  const SizedBox(height: 2),

                  // Ürün ekle + Paket ekle + Barkod
                  // Alista paket yok (paket fiyati satis kavrami).
                  Row(children: [
                    Expanded(child: _addProductButton()),
                    if (!_isPurchase) ...[
                      const SizedBox(width: 8),
                      Expanded(child: _addBundleButton()),
                    ],
                    const SizedBox(width: 8),
                    _barcodeButton(),
                  ]),
                  const SizedBox(height: 14),

                  // Toplamlar
                  _totalsCard(),
                  const SizedBox(height: 18),

                  // Ödeme planı
                  _sectionLabel(l.ordersFormPaymentPlan),
                  const SizedBox(height: 10),
                  Row(children: [
                    _payButton(
                        icon: Icons.account_balance_wallet_outlined,
                        label: l.ordersFormSinglePayment,
                        value: 'tek'),
                    const SizedBox(width: 8),
                    _payButton(
                        icon: Icons.event_repeat_outlined,
                        label: l.ordersFormInstallmentsMode,
                        value: 'vadeli'),
                  ]),
                  if (_pay == 'vadeli') ...[
                    const SizedBox(height: 12),
                    _labeled(l.ordersFormInstallmentCount, _installmentField()),
                    const SizedBox(height: 10),
                    _installmentChips(),
                  ],
                  const SizedBox(height: 12),
                  _labeled(
                    _pay == 'vadeli' ? l.ordersFormFirstDue : l.ordersFormDue,
                    _dueField(_paymentPlan.effectiveFirstDue, () async {
                      final d = await _pickDay(_paymentPlan.effectiveFirstDue);
                      if (d != null &&
                          mounted &&
                          await _confirmRegenerate(datesOnly: true)) {
                        setState(() {
                          _firstDue = d;
                          _dueOverrides
                              .clear(); // sonraki taksitler yeni gune gore
                        });
                      }
                    }),
                  ),
                  if (_pay == 'vadeli')
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(l.ordersFormInstallmentHint,
                          style: context.type.caption),
                    ),
                  const SizedBox(height: 14),

                  // Ödeme takvimi
                  Row(children: [
                    Expanded(
                      child: Text(l.ordersFormSchedule,
                          style: context.type.caption
                              .copyWith(fontWeight: FontWeight.w700)),
                    ),
                    if (_planEdited)
                      TextButton.icon(
                        onPressed: () async {
                          if (await _confirmRegenerate()) {
                            setState(_resetPlanEdits);
                          }
                        },
                        icon: const Icon(Icons.restart_alt, size: 16),
                        label: Text(l.ordersFormReset),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  KeyedSubtree(key: _planKey, child: _planList()),
                  const SizedBox(height: 16),

                  // Sözleşme (yalnız satış teklifi)
                  if (_direction == 'sale') ...[
                    _contractSection(),
                    const SizedBox(height: 12)
                  ],

                  // Açıklama (aç/kapa)
                  _noteSection(),
                ]),
          ),
        ),
      ],
    );
  }

  // ---------- alt widget'lar ----------

  /// Dokunulabilir secim kutusu (GestureDetector yerine): InkWell geri
  /// bildirimi, ekran okuyucu icin dugme/secili bilgisi ve >= 44 dp hedef.
  Widget _tapBox({
    required VoidCallback? onTap,
    required Widget child,
    required Color color,
    Color? border,
    bool? selected,
    double radius = 12,
    bool expand = false,
    EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 14),
  }) {
    final r = BorderRadius.circular(radius);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: color,
        borderRadius: r,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: r,
              border: border == null ? null : Border.all(color: border),
            ),
            child: Center(widthFactor: expand ? null : 1, child: child),
          ),
        ),
      ),
    );
  }

  Widget _dirButton(
      {required IconData icon, required String label, required String value}) {
    final p = context.palette;
    final sel = _direction == value;
    return Expanded(
      child: _tapBox(
        // Kayitli siparisin yonu degismez.
        onTap: _isEdit ? null : () => _setDirection(value),
        selected: sel,
        expand: true,
        color: sel ? p.primary : p.surface,
        border: sel ? p.primary : p.line2,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 17, color: sel ? p.onPrimary : p.ink2),
          const SizedBox(width: 8),
          Text(label,
              style: context.type.body.copyWith(
                  fontWeight: FontWeight.w800,
                  color: sel ? p.onPrimary : p.ink2)),
        ]),
      ),
    );
  }

  /// Sunucuda aramali partner secici; yone gore musteri/tedarikci listeler.
  Widget _partnerField() {
    final p = context.palette;
    final purchase = _direction == 'purchase';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PartnerPickerField(
        name: _customerId == null
            ? null
            : (_customerName.isEmpty
                ? context.l10n.ordersFormSavedPartner
                : _customerName),
        title: purchase
            ? context.l10n.ordersFormPickSupplier
            : context.l10n.ordersFormPickCustomer,
        search: (q) => _repo.searchPartners(q,
            role: purchase ? 'supplier' : 'customer', activeOnly: true),
        onPicked: _onPartner,
      ),
      if (_partnerError != null)
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(_partnerError!,
              style: context.type.caption.copyWith(color: p.danger)),
        ),
    ]);
  }

  Widget _contactField() {
    final p = context.palette;
    final l = context.l10n;
    if (_customerId == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2, style: BorderStyle.solid),
        ),
        child: Text(l.ordersFormPickCompanyFirst,
            style: context.type.bodySm.copyWith(color: p.ink3)),
      );
    }
    if (_contactsLoading) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          SizedBox(
              height: 15,
              width: 15,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.ink3)),
          const SizedBox(width: 10),
          Text(l.ordersFormLoading,
              style: context.type.bodySm.copyWith(color: p.ink3)),
        ]),
      );
    }
    if (_contactsError != null) {
      return Row(children: [
        Expanded(
          child: Text(l.ordersFormContactsError('$_contactsError'),
              style: context.type.bodySm.copyWith(color: p.danger)),
        ),
        TextButton(
            onPressed: () => _loadContacts(_customerId!),
            child: Text(l.commonRetry)),
      ]);
    }
    if (_contacts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Text(l.ordersFormNoContacts,
            style: context.type.bodySm.copyWith(color: p.ink3)),
      );
    }
    // '' = Belirtilmedi (yetkili secmeden de teklif kaydedilebilir).
    return KeyedSubtree(
      key: ValueKey('ct-$_customerId-${_contacts.length}-$_contactId'),
      child: _dropdown<String>(
        value: _contactId ?? '',
        items: [
          DropdownMenuItem(
            value: '',
            child: Text(l.ordersDeliverNotSpecified,
                style: TextStyle(color: p.ink3)),
          ),
          for (final c in _contacts)
            DropdownMenuItem(
              value: '${c['id']}',
              child: Text(_contactLabel(c), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) =>
            setState(() => _contactId = (v == null || v.isEmpty) ? null : v),
      ),
    );
  }

  String _contactLabel(Map<String, dynamic> c) {
    final name = (c['name'] ?? '').toString();
    final title = (c['title'] ?? '').toString();
    return title.isEmpty ? name : '$name — $title';
  }

  Widget _dateField() {
    final p = context.palette;
    return InkWell(
      onTap: _pickOrderDate,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Expanded(
            child: Text(_planDate(_orderDate), style: context.type.body),
          ),
          Icon(Icons.calendar_today_outlined, size: 17, color: p.ink3),
        ]),
      ),
    );
  }

  Widget _curButton(String c) {
    final p = context.palette;
    final sel = _currency == c;
    return _tapBox(
        onTap: () => _onCurrency(c),
        selected: sel,
        radius: 10,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        color: sel ? p.primaryTint : p.surface,
        border: sel ? p.primary : p.line2,
        child: Text(c,
            style: context.type.label.copyWith(fontWeight: FontWeight.w800)));
  }

  /// Kalem/paket kaldirma: hemen kalkar, SnackBar'daki "Geri al" ile doner.
  void _removeLine(Object e, String message) {
    final at = _lines.indexOf(e);
    if (at < 0) return;
    setState(() => _lines.removeAt(at));
    _trash.add(e);
    final m = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    m.showSnackBar(_bar(
      message,
      action: SnackBarAction(
        label: context.l10n.commonUndo,
        onPressed: () {
          if (!mounted || _lines.contains(e)) return;
          _trash.remove(e);
          setState(() => _lines.insert(at.clamp(0, _lines.length), e));
        },
      ),
    ));
  }

  Widget _emptyProducts() {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Text(context.l10n.ordersFormNoProducts,
          style: context.type.bodySm.copyWith(color: p.ink3)),
    );
  }

  Widget _itemCard(_ItemRow row) {
    if (_isPurchase) return _purchaseItemCard(row);
    final p = context.palette;
    final l = context.l10n;
    final hasProduct = row.productId != null;
    final campaign = _campaign(row);
    final hasCampaign = hasProduct && campaign > 0;
    final tiers = hasProduct ? _tiers(row) : const <PriceTier>[];
    final tier = activeTier(tiers, row.qty);
    final next = nextTier(tiers, row.qty);
    // Liste fiyati ustu cizili gosterilir: kampanya ya da kademe varsa.
    final reduced =
        hasCampaign || (tier != null && _unit(row) < _listUnit(row));
    return Container(
      key: row.cardKey,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Column(children: [
        // Ürün seçimi + kampanya + sil
        Row(children: [
          Expanded(child: _productField(row)),
          if (tier != null) ...[
            const SizedBox(width: 8),
            _campaignBadge(l.ordersFormTier(qty(tier.minQty))),
          ] else if (hasCampaign) ...[
            const SizedBox(width: 8),
            _campaignBadge(l.ordersFormCampaign(qty(campaign))),
          ],
          if (_lines.length > 1) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: l.ordersFormRemoveLine,
              onPressed: () => _removeLine(row, l.ordersFormLineRemoved),
              icon: Icon(Icons.delete_outline, size: 20, color: p.ink3),
            ),
          ],
        ]),
        // Birim fiyat (üründen)
        if (hasProduct) ...[
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(l.ordersFormUnitPrice,
                style: context.type.label
                    .copyWith(color: p.ink3, fontWeight: FontWeight.w600)),
            Row(children: [
              if (reduced)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    money(_listUnit(row), currency: _currency),
                    style: context.type.bodySm.copyWith(
                        color: p.ink3,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.lineThrough),
                  ),
                ),
              Text(money(_discountedUnit(row), currency: _currency),
                  style: context.type.button),
            ]),
          ]),
          if (next != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                l.ordersFormNextTier(
                    qty(next.minQty),
                    money(_prodToForm(row, next.unitPrice),
                        currency: _currency)),
                key: const ValueKey('next-tier'),
                style: context.type.caption.copyWith(color: p.primaryInk),
              ),
            ),
          ],
        ],
        const SizedBox(height: 12),
        // Miktar + İskonto (%) + İskontolu adet (boş = tümü)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: _labeledSm(
                  l.ordersQuantity,
                  _numField(row.qtyC, l.ordersQuantity,
                      dense: true, validator: (v) => amountText(v)))),
          const SizedBox(width: 10),
          Expanded(
              child: _labeledSm(
                  l.ordersFormDiscount,
                  _numField(row.discC, '0',
                      dense: true, validator: (v) => percentText(v)))),
          const SizedBox(width: 10),
          Expanded(
              child: _labeledSm(
                  l.ordersFormDiscountQty,
                  _numField(row.discQtyC, l.ordersFormDiscountQtyHint,
                      dense: true, validator: (v) => amountText(v)))),
        ]),
        if (row.partialDisc) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              l.ordersFormPartialDiscount(
                  qty(row.qty), qty(row.discQty), qty(row.lineDisc)),
              style: context.type.caption
                  .copyWith(color: p.accentInk, fontWeight: FontWeight.w600),
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Satır tutarı
        Container(
          padding: const EdgeInsets.only(top: 9),
          decoration:
              BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(l.ordersFormLineTotal, style: context.type.caption),
            Text(money(_base(row) + _tax(row), currency: _currency),
                style: context.type.title),
          ]),
        ),
      ]),
    );
  }

  /// Alis kalemi: urun, miktar, birim fiyat (KDV haric; varsayilan kart
  /// maliyeti) ve KDV %. Iskonto/kampanya/kademe yok; eski kayittaki satir
  /// iskontosu salt okunur gosterilir ve aynen kaydedilir.
  Widget _purchaseItemCard(_ItemRow row) {
    final p = context.palette;
    final l = context.l10n;
    return Container(
      key: row.cardKey,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(child: _productField(row)),
          if (_lines.length > 1) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: l.ordersFormRemoveLine,
              onPressed: () => _removeLine(row, l.ordersFormLineRemoved),
              icon: Icon(Icons.delete_outline, size: 20, color: p.ink3),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              flex: 3,
              child: _labeledSm(
                  l.ordersQuantity,
                  _numField(row.qtyC, l.ordersQuantity,
                      dense: true, validator: (v) => amountText(v)))),
          const SizedBox(width: 10),
          Expanded(
              flex: 4,
              child: _labeledSm(
                  l.ordersFormPurchaseUnitPrice(_currency),
                  KeyedSubtree(
                    key: const ValueKey('purchase-price'),
                    child: _numField(row.priceC, '0',
                        dense: true, validator: (v) => amountText(v)),
                  ))),
          const SizedBox(width: 10),
          Expanded(
              flex: 2,
              child: _labeledSm(
                  l.ordersFormVatRate,
                  _numField(row.vatC, '0',
                      dense: true,
                      validator: (v) => percentText(v, required: true)))),
        ]),
        if (row.legacyDisc != 0) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              l.ordersFormLegacyDiscount(
                  money(row.legacyDisc, currency: _currency)),
              key: const ValueKey('legacy-discount'),
              style: context.type.caption.copyWith(color: p.ink2),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.only(top: 9),
          decoration:
              BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(l.ordersFormLineTotal, style: context.type.caption),
            Text(money(_base(row) + _tax(row), currency: _currency),
                style: context.type.title),
          ]),
        ),
      ]),
    );
  }

  /// Satırın ürün alanı: dokununca aramalı (ad / stok kodu / barkod + kamera)
  /// tek seçimli ürün seçici açılır.
  Widget _productField(_ItemRow row) {
    final p = context.palette;
    final name = (_product(row)['name'] ?? '').toString();
    final has = row.productId != null && name.isNotEmpty;
    return InkWell(
      onTap: () => _changeRowProduct(row),
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Icon(Icons.search, size: 18, color: p.ink3),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              has ? name : context.l10n.ordersFormSearchProduct,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  context.type.body.copyWith(color: has ? p.onSurface : p.ink3),
            ),
          ),
          Icon(Icons.expand_more, size: 20, color: p.ink3),
        ]),
      ),
    );
  }

  Widget _campaignBadge(String label) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
          color: p.accentBg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.sell_outlined, size: 12, color: p.accentInk),
        const SizedBox(width: 4),
        Text(label,
            style: context.type.micro
                .copyWith(fontWeight: FontWeight.w800, color: p.accentInk)),
      ]),
    );
  }

  Widget _addProductButton() {
    final p = context.palette;
    return _tapBox(
      onTap: _pickProducts,
      expand: true,
      radius: 11,
      color: p.primaryTint,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.add, size: 16, color: p.primaryInk),
        const SizedBox(width: 7),
        Flexible(
          child: Text(context.l10n.ordersFormAddProduct,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySm
                  .copyWith(fontWeight: FontWeight.w800, color: p.primaryInk)),
        ),
      ]),
    );
  }

  Widget _addBundleButton() {
    final p = context.palette;
    return _tapBox(
      onTap: _addBundle,
      expand: true,
      radius: 11,
      color: p.accentBg,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.inventory_2_outlined, size: 16, color: p.accentInk),
        const SizedBox(width: 7),
        Flexible(
          child: Text(context.l10n.ordersFormAddBundle,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySm
                  .copyWith(fontWeight: FontWeight.w800, color: p.accentInk)),
        ),
      ]),
    );
  }

  Widget _barcodeButton() {
    final p = context.palette;
    return Tooltip(
      message: context.l10n.ordersFormAddByBarcode,
      child: Semantics(
        label: context.l10n.ordersFormAddByBarcode,
        child: _tapBox(
          onTap: _scanBarcode,
          radius: 11,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          color: p.surface,
          border: p.line2,
          child: Icon(Icons.qr_code_scanner, size: 18, color: p.ink2),
        ),
      ),
    );
  }

  // ---------- paket kartı ----------

  Widget _groupCard(_BundleGroup g) {
    final p = context.palette;
    final l = context.l10n;
    final list = _groupList(g);
    final price = _groupPrice(g);
    final saving = list > 0 ? (1 - price / list) * 100 : 0.0;
    final total = _groupBase(g) + _groupTax(g);

    String priceNote() {
      if (g.overridePrice != null) return l.ordersFormPriceManual;
      if (g.linesEdited && g.ratio != null) {
        return l.ordersFormPriceRatioKept;
      }
      return l.ordersFormBundlePrice;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Başlık: ikon + ad + rozetler + menü
        Container(
          color: p.accentBg,
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: p.surface, borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.inventory_2_outlined,
                  size: 18, color: p.accentInk),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.button),
                    const SizedBox(height: 2),
                    Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(l.ordersFormBundleCount(g.lines.length),
                              style: context.type.caption.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: p.accentInk)),
                          if (g.customized)
                            _tinyBadge(
                                l.ordersFormCustomized, p.surface, p.ink2),
                        ]),
                  ]),
            ),
            PopupMenuButton<String>(
              tooltip: l.ordersFormBundleActions,
              icon: Icon(Icons.more_vert, color: p.ink2),
              color: p.surface,
              onSelected: (v) {
                if (v == 'dissolve') _dissolveGroup(g);
                if (v == 'remove') _removeLine(g, l.ordersFormBundleRemoved);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'dissolve',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.call_split, size: 20),
                    title: Text(l.ordersFormDissolve),
                    subtitle: Text(l.ordersFormDissolveHint),
                  ),
                ),
                PopupMenuItem(
                  value: 'remove',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading:
                        Icon(Icons.delete_outline, size: 20, color: p.danger),
                    title: Text(l.ordersFormRemoveBundle,
                        style: TextStyle(color: p.danger)),
                  ),
                ),
              ],
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _labeledSm(
              l.ordersFormBundleQty,
              _stepper(
                g.count,
                onChanged: (v) => setState(() => g.count = v),
                onTap: () async {
                  final v = await _askNumber(l.ordersFormBundleQty, g.count);
                  if (v != null) setState(() => g.count = v);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _labeledSm(
                g.vat == VatMode.incl
                    ? l.ordersFormBundlePriceIncl
                    : l.ordersFormBundlePriceExcl,
                TextField(
                  controller: g.priceC,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [ThousandsInputFormatter()],
                  onChanged: (t) => _groupSetPrice(g, t),
                  style:
                      context.type.body.copyWith(fontWeight: FontWeight.w700),
                  decoration: _inputDec(
                          money(g.vat == VatMode.incl
                              ? vatInclusive(price, _groupVatRate(g))
                              : price),
                          fill: p.surface)
                      .copyWith(
                    hintStyle:
                        context.type.body.copyWith(fontWeight: FontWeight.w700),
                    suffixText: _currency,
                  ),
                ),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Row(children: [
            VatModeToggle(mode: g.vat, onChanged: (m) => _groupSetVat(g, m)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                g.vat == VatMode.incl
                    ? l.ordersFormExclSaved(money(price, currency: _currency))
                    : l.ordersFormInclAmount(money(
                        vatInclusive(price, _groupVatRate(g)),
                        currency: _currency)),
                style: context.type.caption,
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
          child: Row(children: [
            Expanded(
              child: Text(
                l.ordersFormPriceNote(
                    priceNote(), money(list, currency: _currency)),
                style: context.type.caption,
              ),
            ),
            if (saving.abs() >= 0.05)
              _tinyBadge(
                saving > 0
                    ? l.ordersFormSaving(
                        qty(double.parse(saving.toStringAsFixed(1))))
                    : l.ordersFormAboveList,
                saving > 0 ? p.primaryTint : p.dangerBg,
                saving > 0 ? p.primaryInk : p.danger,
              ),
          ]),
        ),
        if (g.overridePrice != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: TextButton(
                  onPressed: () => _groupResetPrice(g),
                  child: Text(l.ordersFormResetBundlePrice)),
            ),
          ),
        // İçerik aç/kapa
        InkWell(
          onTap: () => setState(() => g.expanded = !g.expanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(children: [
              Icon(g.expanded ? Icons.expand_less : Icons.expand_more,
                  size: 20, color: p.primary),
              const SizedBox(width: 6),
              Text(
                  g.expanded
                      ? l.ordersFormHideContents
                      : l.ordersFormShowContents,
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w800, color: p.primary)),
              const Spacer(),
              if (!g.expanded)
                Flexible(
                  flex: 2,
                  child: Text(
                    g.lines
                        .map((e) => '${qty(e.perPackage * g.count)}× ${e.name}')
                        .join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: context.type.caption,
                  ),
                ),
            ]),
          ),
        ),
        if (g.expanded) _groupLines(g),
        // Paket tutarı (KDV dahil) — kalem kartlarındaki "Satır tutarı" ile aynı
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration:
              BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(l.ordersFormBundleTotal, style: context.type.caption),
            Text(money(total, currency: _currency), style: context.type.title),
          ]),
        ),
      ]),
    );
  }

  Widget _groupLines(_BundleGroup g) {
    final p = context.palette;
    final t = context.l10n;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < g.lines.length; i++)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.line))),
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        if (g.lines[i].category != null) ...[
                          const CategoryBadge(),
                          const SizedBox(width: 6)
                        ],
                        Flexible(
                          child: Text(g.lines[i].name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.bodySm.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: p.onSurface)),
                        ),
                      ]),
                      const SizedBox(height: 2),
                      Text(
                        g.count == 1
                            ? '${money(_lineUnit(g.lines[i]), currency: _currency)} / ${g.lines[i].unit}'
                            : t.ordersFormPerPackage(
                                qty(g.lines[i].perPackage * g.count),
                                g.lines[i].unit),
                        style: context.type.caption,
                      ),
                    ]),
              ),
              const SizedBox(width: 6),
              _stepper(
                g.lines[i].perPackage,
                onChanged: (v) => _groupSetLineQty(g, g.lines[i], v),
                onTap: () async {
                  final l = g.lines[i];
                  final v =
                      await _askNumber(l.name, l.perPackage, suffix: l.unit);
                  if (v != null) _groupSetLineQty(g, l, v);
                },
              ),
              IconButton(
                tooltip: g.lines.length > 1
                    ? t.ordersFormRemoveFromBundle
                    : t.ordersFormLastLine,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close,
                    size: 17, color: g.lines.length > 1 ? p.ink3 : p.line2),
                onPressed: g.lines.length > 1
                    ? () => _groupRemoveLine(g, g.lines[i])
                    : null,
              ),
            ]),
          ),
        Wrap(alignment: WrapAlignment.center, children: [
          TextButton.icon(
            onPressed: () => _groupAddProducts(g),
            icon: const Icon(Icons.add, size: 18),
            label: Text(t.ordersFormAddToBundle),
          ),
          if (_direction == 'sale')
            TextButton.icon(
              onPressed: () => _groupAddCategories(g),
              icon: const Icon(Icons.category_outlined, size: 18),
              label: Text(t.ordersFormAddCategory),
            ),
        ]),
      ]),
    );
  }

  Widget _stepper(double value,
      {required ValueChanged<double> onChanged, VoidCallback? onTap}) {
    final p = context.palette;
    // Dokunma hedefi >= 44 dp; ikon-yalniz dugme tooltip tasir.
    Widget btn(IconData ic, String tip, VoidCallback? on) => Tooltip(
          message: tip,
          child: InkWell(
            onTap: on,
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
                width: 44,
                height: 44,
                child:
                    Icon(ic, size: 16, color: on == null ? p.line2 : p.ink2)),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line2),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(Icons.remove, context.l10n.ordersFormDecrease,
            value > 1 ? () => onChanged(value - 1) : null),
        InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 32),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(qty(value),
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
          ),
        ),
        btn(Icons.add, context.l10n.ordersFormIncrease,
            () => onChanged(value + 1)),
      ]),
    );
  }

  Widget _tinyBadge(String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: context.type.micro
                .copyWith(fontWeight: FontWeight.w800, color: fg)),
      );

  Widget _totalsCard() {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _totRow(context.l10n.ordersSubtotal, _grossSubtotal),
        if (generalDiffKind(_discount) != GeneralDiffKind.none) ...[
          const SizedBox(height: 6),
          // Alista negatif fark: "Fatura farki" (toplama eklenir).
          _totRow(
              generalDiffKind(_discount) == GeneralDiffKind.surcharge
                  ? context.l10n.ordersInvoiceDifference
                  : context.l10n.ordersGeneralDiscount,
              -_discount),
          const SizedBox(height: 6),
          _totRow(context.l10n.ordersVatBase, _subtotal),
        ],
        const SizedBox(height: 6),
        _totRow(context.l10n.ordersVat, _taxTotal),
        Divider(color: p.line, height: 20),
        _totRow(context.l10n.ordersGrandTotal, _grand, bold: true),
        Divider(color: p.line, height: 24),
        KeyedSubtree(
            key: _customKey,
            child:
                _isPurchase ? _invoiceTotalSection() : _customTotalSection()),
      ]),
    );
  }

  String _customIssueText(CustomTotalIssue issue) => switch (issue) {
        CustomTotalIssue.tooHigh => l10nCurrent.ordersFormCustomTotalTooHigh(
            money(_calculatedTotal, currency: _currency)),
        CustomTotalIssue.invalid => l10nCurrent.ordersFormCustomTotalInvalid,
        CustomTotalIssue.noBase => l10nCurrent.ordersFormInvoiceTotalNoBase,
      };

  /// Alis: "Fatura genel toplami (KDV dahil)" (istege bagli). Hesaplanandan
  /// kucuk ya da buyuk olabilir; fark kalemlere matrahlari oraninda dagitilir
  /// (buyukse fatura farki). API kaynak dogrudur (order/custom_total_logic.go).
  Widget _invoiceTotalSection() {
    final p = context.palette;
    final l = context.l10n;
    final custom = _custom;
    final d = custom.issue == null ? custom.discount : 0.0;
    final kind = generalDiffKind(d);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.ordersFormInvoiceTotal,
          style: context.type.caption.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      TextFormField(
        key: const ValueKey('invoice-total'),
        controller: _customC,
        validator: (_) {
          final i = _custom.issue;
          return i == null ? null : _customIssueText(i);
        },
        autovalidateMode: AutovalidateMode.onUserInteraction,
        textInputAction: TextInputAction.done,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        style: context.type.body,
        decoration: _inputDec(l.ordersFormInvoiceTotalHint(
                money(_calculatedTotal, currency: _currency)))
            .copyWith(
          suffixIcon: _customC.text.isEmpty
              ? null
              : IconButton(
                  tooltip: l.ordersFormInvoiceTotalClear,
                  icon: Icon(Icons.close, size: 18, color: p.ink3),
                  onPressed: () => setState(_customC.clear),
                ),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 6),
      Text(
          switch (kind) {
            GeneralDiffKind.surcharge =>
              l.ordersFormInvoiceTotalSurcharge(money(-d, currency: _currency)),
            GeneralDiffKind.discount =>
              l.ordersFormInvoiceTotalDiscount(money(d, currency: _currency)),
            GeneralDiffKind.none => l.ordersFormInvoiceTotalHelp,
          },
          style: context.type.caption),
    ]);
  }

  /// Ozel toplam: yazilan tutar (KDV dahil/haric) ile hesaplanan arasindaki
  /// fark tek genel iskonto olur; hesaplanandan buyuk olamaz. Net birim fiyati
  /// maliyetin altina dusen kalem uyarilir (kayit engellenmez).
  Widget _customTotalSection() {
    final p = context.palette;
    final l = context.l10n;
    final custom = _custom;
    final below = _belowCostNames;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.ordersFormCustomTotal,
          style: context.type.caption.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      TextFormField(
        controller: _customC,
        validator: (_) {
          final i = _custom.issue;
          return i == null ? null : _customIssueText(i);
        },
        autovalidateMode: AutovalidateMode.onUserInteraction,
        textInputAction: TextInputAction.done,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        style: context.type.body,
        decoration: _inputDec(l.ordersFormCustomTotalHint(
                money(_calculatedTotal, currency: _currency)))
            .copyWith(
          // Para birimi ipucunda; suffixText takvim tutar alanlarini ayirt eder.
          suffixIcon: _customC.text.isEmpty
              ? null
              : IconButton(
                  tooltip: l.ordersFormCustomTotalClear,
                  icon: Icon(Icons.close, size: 18, color: p.ink3),
                  onPressed: () => setState(_customC.clear),
                ),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      VatModeToggle(
        mode: _customIncl ? VatMode.incl : VatMode.excl,
        onChanged: (m) => setState(() => _customIncl = m == VatMode.incl),
      ),
      const SizedBox(height: 6),
      Text(
          custom.issue == null && custom.discount > 0
              ? l.ordersFormCustomTotalDiscount(
                  money(custom.discount, currency: _currency))
              : l.ordersFormCustomTotalHelp,
          style: context.type.caption),
      if (below.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(l.ordersFormCustomTotalBelowCost(below.join(', ')),
              style: context.type.caption.copyWith(color: p.danger)),
        ),
    ]);
  }

  Widget _totRow(String label, double value, {bool bold = false}) {
    final p = context.palette;
    // Buyuk tutar + dar ekranda tutar kucultulerek sigdirilir (tasma yok).
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label,
          style: bold
              ? context.type.button
              : context.type.bodySm.copyWith(color: p.ink3)),
      const SizedBox(width: 12),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(money(value, currency: _currency),
              style: bold
                  ? context.type.headline
                      .copyWith(letterSpacing: 0, color: p.primaryInk)
                  : context.type.body.copyWith(fontWeight: FontWeight.w700)),
        ),
      ),
    ]);
  }

  Widget _payButton(
      {required IconData icon, required String label, required String value}) {
    final p = context.palette;
    final sel = _pay == value;
    return Expanded(
      child: _tapBox(
        onTap: () async {
          if (_pay == value || !await _confirmRegenerate()) return;
          setState(() {
            _pay = value;
            _resetPlanEdits(firstDue: true); // tek: siparis gunu, vadeli: +1 ay
          });
        },
        selected: sel,
        expand: true,
        color: sel ? p.primary : p.surface,
        border: sel ? p.primary : p.line2,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 16, color: sel ? p.onPrimary : p.ink2),
          const SizedBox(width: 7),
          // Secili cipte metin ikonla ayni on-renk (eskiden gri kaliyordu).
          Text(label,
              style: context.type.bodySm.copyWith(
                  fontWeight: FontWeight.w800,
                  color: sel ? p.onPrimary : p.ink2)),
        ]),
      ),
    );
  }

  Widget _installmentField() {
    return TextField(
      controller: _instC,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: context.type.body,
      decoration: _inputDec(context.l10n.ordersFormInstallmentCount),
      onChanged: (v) async {
        if (!await _confirmRegenerate()) {
          // Vazgecildi: eski taksit sayisi geri yazilir.
          _instC.text = '$_installments';
          return;
        }
        setState(() {
          _installments = int.tryParse(v) ?? 1;
          _resetPlanEdits();
        });
      },
    );
  }

  Widget _installmentChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final n in const [2, 3, 6, 9, 12]) _instChip(n)
      ],
    );
  }

  Widget _instChip(int n) {
    final p = context.palette;
    final sel = _installments == n;
    return _tapBox(
      onTap: () async {
        if (_installments == n || !await _confirmRegenerate()) return;
        setState(() {
          _installments = n;
          _resetPlanEdits();
          _instC.text = '$n';
          _instC.selection =
              TextSelection.collapsed(offset: _instC.text.length);
        });
      },
      selected: sel,
      radius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      color: sel ? p.primary : p.surface,
      border: sel ? p.primary : p.line2,
      child: Text(context.l10n.ordersFormInstallments(n),
          style:
              context.type.label.copyWith(color: sel ? p.onPrimary : p.ink2)),
    );
  }

  /// Takvim satirlari: tarih (dokun -> sec) ve vadelide tutar (yazilabilir).
  /// Elle degistirilenler vurgulanir; toplam tutmazsa uyari + esitle.
  Widget _planList() {
    final p = context.palette;
    final plan = _paymentPlan;
    final rows = plan.entries;
    final editable = _pay == 'vadeli';
    _syncAmountControllers(rows);
    final err = plan.error;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: err == null ? p.line : p.danger),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: EdgeInsets.symmetric(
                  horizontal: 12, vertical: editable ? 7 : 11),
              decoration: BoxDecoration(
                border: i == rows.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: p.line)),
              ),
              child: Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: p.primaryTint,
                      borderRadius: BorderRadius.circular(8)),
                  child: Text('${rows[i].no}',
                      style: context.type.caption.copyWith(
                          fontWeight: FontWeight.w800, color: p.primaryInk)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      final d = await _pickDay(rows[i].due);
                      if (d == null) return;
                      setState(() =>
                          i == 0 ? (_firstDue = d) : (_dueOverrides[i] = d));
                    },
                    // Dokunma hedefi >= 44 dp.
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                          vertical: 6, horizontal: 4),
                      child: Row(children: [
                        Flexible(
                          child: Text(_planDate(rows[i].due),
                              style: context.type.bodySm.copyWith(
                                  fontWeight: rows[i].customDate
                                      ? FontWeight.w700
                                      : FontWeight.w400)),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.edit_calendar_outlined,
                            size: 14, color: p.ink3),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (editable)
                  SizedBox(
                    width: 128,
                    child: TextField(
                      controller: _amountCs[i],
                      focusNode: _amountFocus[i],
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [ThousandsInputFormatter()],
                      textAlign: TextAlign.right,
                      style: context.type.bodySm.copyWith(
                          fontWeight: FontWeight.w800,
                          color: rows[i].customAmount
                              ? p.primaryInk
                              : p.onSurface),
                      decoration: _inputDec('0',
                              fill: rows[i].customAmount
                                  ? p.primaryTint
                                  : p.surface)
                          .copyWith(
                              isDense: true,
                              suffixText: _currency,
                              suffixStyle: context.type.micro
                                  .copyWith(fontWeight: FontWeight.w400)),
                      onChanged: (v) => setState(() {
                        final n = double.tryParse(unformatInput(v));
                        if (n == null) {
                          _amountOverrides.remove(i); // bos: otomatik paya don
                        } else {
                          _amountOverrides[i] = n;
                        }
                      }),
                    ),
                  )
                else
                  Text(money(rows[i].amount, currency: _currency),
                      style: context.type.bodySm.copyWith(
                          fontWeight: FontWeight.w800, color: p.onSurface)),
              ]),
            ),
        ]),
      ),
      if (err != null) ...[
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.error_outline, size: 15, color: p.danger),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                context.l10n.ordersFormPlanMismatch(
                    err,
                    money(plan.scheduledTotal, currency: _currency),
                    money(_grand, currency: _currency)),
                style: context.type.caption
                    .copyWith(color: p.danger, fontWeight: FontWeight.w600)),
          ),
          if (_amountOverrides.isNotEmpty)
            TextButton(
                onPressed: () async {
                  if (await _confirmRegenerate()) {
                    setState(_amountOverrides.clear);
                  }
                },
                child: Text(context.l10n.ordersFormEqualize)),
        ]),
      ] else if (editable && _amountOverrides.isNotEmpty) ...[
        // Elle tutar girildiyse kalan fark canli gosterilir.
        const SizedBox(height: 6),
        Text(
            context.l10n.ordersFormPlanRemaining(
                money(plan.scheduledTotal, currency: _currency),
                money(_grand - plan.scheduledTotal, currency: _currency)),
            style: context.type.caption),
      ],
    ]);
  }

  /// Tutar alanlari: satir sayisina gore controller; elle yazilmayan ve odakta
  /// olmayan alanlar hesaplanan paya gore guncellenir.
  void _syncAmountControllers(List<PlanEntry> rows) {
    while (_amountCs.length < rows.length) {
      _amountCs.add(TextEditingController());
      _amountFocus.add(FocusNode());
    }
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].customAmount || _amountFocus[i].hasFocus) continue;
      final text = numToInput(rows[i].amount);
      if (_amountCs[i].text != text) _amountCs[i].text = text;
    }
  }

  Widget _dueField(DateTime d, VoidCallback onTap) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Expanded(child: Text(_planDate(d), style: context.type.body)),
          Icon(Icons.calendar_today_outlined, size: 17, color: p.ink3),
        ]),
      ),
    );
  }

  String _planDate(DateTime d) => dayText(d);

  Future<void> _loadContractName(String id) async {
    try {
      final t = await ContractRepository().get(id);
      if (mounted && _contractId == id) {
        setState(() => _contractName = (t['name'] ?? '').toString());
      }
    } catch (_) {
      // Ad alinamazsa kart "Sözleşme" yazar; secim (id) korunur ve kaydedilir.
    }
  }

  Future<void> _pickContract() async {
    final t = await showContractPicker(context, selectedId: _contractId);
    if (t == null || !mounted) return;
    setState(() {
      _contractId = '${t['id']}';
      _contractName = (t['name'] ?? '').toString();
    });
  }

  // ---------- opsiyon arayuzu ----------

  /// "Opsiyon ekle" menusu: aktif opsiyonun kopyasi ya da bos opsiyon.
  Widget _addOptionMenu({required Widget child}) {
    final l = context.l10n;
    return PopupMenuButton<bool>(
      tooltip: l.ordersOptionsAdd,
      onSelected: (copy) => _addOption(copy: copy),
      itemBuilder: (_) => [
        PopupMenuItem(value: true, child: Text(l.ordersOptionsCopy)),
        PopupMenuItem(value: false, child: Text(l.ordersOptionsEmpty)),
      ],
      child: child,
    );
  }

  Widget _optionsSection() {
    final p = context.palette;
    final l = context.l10n;
    if (_opts.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: _addOptionMenu(
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 15),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: p.line2),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.layers_outlined, size: 15, color: p.ink2),
              const SizedBox(width: 8),
              Text(l.ordersOptionsAdd,
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
    }
    final d = _opts[_active];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _sectionLabel(l.ordersOptionsTitle),
      const SizedBox(height: 4),
      Text(l.ordersOptionsHint, style: context.type.caption),
      const SizedBox(height: 10),
      // Sekmeler: ad + genel toplam (karsilastirma).
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < _opts.length; i++)
          _tapBox(
            onTap: () => _switchOption(i),
            selected: i == _active,
            radius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: i == _active ? p.primary : p.surface,
            border: i == _active ? p.primary : p.line2,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(optionDisplayLabel(_opts[i].labelC.text, i),
                        style: context.type.label.copyWith(
                            fontWeight: FontWeight.w800,
                            color: i == _active ? p.onPrimary : p.onSurface)),
                    if (_opts[i].recommended) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.star_rounded,
                          size: 14,
                          color: i == _active ? p.onPrimary : p.primary),
                    ],
                  ]),
                  Text(
                      i == _active
                          ? money(_grand, currency: _currency)
                          : money(_opts[i].grand, currency: _opts[i].currency),
                      style: context.type.caption.copyWith(
                          color: i == _active ? p.onPrimary : p.ink2)),
                ]),
          ),
        if (_opts.length < maxQuoteOptions)
          _addOptionMenu(
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.primary),
              ),
              child: Icon(Icons.add, color: p.primary),
            ),
          ),
      ]),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.line2),
        ),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            key: ObjectKey(d.labelC),
            controller: d.labelC,
            maxLength: maxOptionLabelLength,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l.ordersOptionsLabel,
              hintText: l.ordersOptionsLabelHint(optionLetter(_active)),
              counterText: '',
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: d.recommended,
              onChanged: _setRecommended,
              title: Text(l.ordersOptionsRecommended,
                  style:
                      context.type.body.copyWith(fontWeight: FontWeight.w700)),
              subtitle: Text(l.ordersOptionsRecommendedHint,
                  style: context.type.caption),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _removeOption,
              style: TextButton.styleFrom(foregroundColor: p.danger),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(l.ordersOptionsRemove),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _contractSection() {
    final p = context.palette;
    final l = context.l10n;
    if (_contractId == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: _tapBox(
            onTap: _pickContract,
            radius: 999,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            color: p.surface,
            border: p.line2,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.description_outlined, size: 15, color: p.ink2),
              const SizedBox(width: 8),
              Text(l.ordersFormAddContract,
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w700)),
            ])),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel(l.ordersFormContract),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: p.primaryTint,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Icon(Icons.description_outlined, size: 18, color: p.primaryInk),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_contractName.isEmpty ? l.ordersFormContract : _contractName,
                  style:
                      context.type.body.copyWith(fontWeight: FontWeight.w800)),
              Text(l.ordersFormContractHint, style: context.type.caption),
            ]),
          ),
          TextButton(onPressed: _pickContract, child: Text(l.ordersFormChange)),
          IconButton(
            tooltip: l.ordersFormRemove,
            onPressed: () => setState(() {
              _contractId = null;
              _contractName = '';
            }),
            icon: Icon(Icons.close, size: 18, color: p.ink3),
          ),
        ]),
      ),
    ]);
  }

  Widget _noteSection() {
    final p = context.palette;
    final l = context.l10n;
    if (!_noteOpen) {
      return Align(
        alignment: Alignment.centerLeft,
        child: _tapBox(
            onTap: () => setState(() => _noteOpen = true),
            radius: 999,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            color: p.surface,
            border: p.line2,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.add, size: 15, color: p.ink2),
              const SizedBox(width: 8),
              Text(l.ordersFormAddNote,
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w700)),
            ])),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: _sectionLabel(l.ordersFormNote)),
        IconButton(
          tooltip: l.ordersFormRemoveNote,
          onPressed: _closeNote,
          icon: Icon(Icons.close, size: 18, color: p.ink3),
        ),
      ]),
      const SizedBox(height: 8),
      TextField(
        controller: _notes,
        maxLines: 3,
        style: context.type.body,
        decoration: _inputDec(l.ordersFormNoteHint),
        onChanged: (_) => setState(() {}),
      ),
    ]);
  }

  /// Aciklamayi kapatir; yazili metin "Geri al" ile geri gelir.
  void _closeNote() {
    final old = _notes.text;
    setState(() {
      _noteOpen = false;
      _notes.clear();
    });
    if (old.trim().isEmpty) return;
    final m = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    m.showSnackBar(_bar(
      context.l10n.ordersFormNoteRemoved,
      action: SnackBarAction(
        label: context.l10n.commonUndo,
        onPressed: () {
          if (!mounted) return;
          setState(() {
            _noteOpen = true;
            _notes.text = old;
          });
        },
      ),
    ));
  }

  // ---------- ortak küçük parçalar ----------

  Widget _sectionLabel(String t) {
    return Text(t.toUpperCase(),
        style: context.type.caption
            .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6));
  }

  Widget _labeled(String label, Widget field) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(label, style: context.type.label),
      ),
      field,
    ]);
  }

  Widget _labeledSm(String label, Widget field) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(label,
            style: context.type.caption.copyWith(fontWeight: FontWeight.w700)),
      ),
      field,
    ]);
  }

  InputDecoration _inputDec(String? hint, {Color? fill}) {
    final p = context.palette;
    OutlineInputBorder b(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide(color: c));
    return InputDecoration(
      hintText: hint,
      hintStyle: context.type.body.copyWith(color: p.ink3),
      filled: true,
      fillColor: fill ?? p.surfaceAlt,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      enabledBorder: b(p.line2),
      border: b(p.line2),
      focusedBorder: b(p.primary),
    );
  }

  Widget _dropdown<T>({
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    String? hint,
    Color? filled,
  }) {
    final p = context.palette;
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      icon: Icon(Icons.expand_more, size: 20, color: p.ink3),
      style: context.type.body,
      dropdownColor: p.surface,
      decoration: _inputDec(null, fill: filled),
      hint: hint == null
          ? null
          : Text(hint, style: context.type.body.copyWith(color: p.ink3)),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _numField(TextEditingController c, String hint,
      {bool dense = false, FormFieldValidator<String>? validator}) {
    final p = context.palette;
    return TextFormField(
      controller: c,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      textInputAction: TextInputAction.next,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [ThousandsInputFormatter()],
      style: context.type.body,
      decoration: _inputDec(hint, fill: dense ? p.surface : null),
      onChanged: (_) => setState(() {}),
    );
  }
}
