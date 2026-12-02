import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../bundles/bundles_module.dart' show showProductPicker;
import '../data/return_repository.dart';
import '../logic/return_math.dart';
import '../returns_module.dart';
import '../../../core/widgets/expired_lot_confirm.dart';
import '../../../core/widgets/partner_picker.dart';
import 'widgets/return_form_parts.dart';
import '../../../l10n/l10n.dart';

/// Degisim gir: musteriden alinan urun(ler) + musteriye verilen urun(ler) ve
/// aradaki fiyat farki. Alinan urun bir siparisten secilebilir (fiyat
/// siparisten gelir) ya da serbest eklenir. Fark pozitifse musteri oder
/// (istenirse kasaya tahsil edilir), negatifse musteriye iade edilir.
class ExchangeFormPage extends StatefulWidget {
  const ExchangeFormPage(
      {super.key,
      this.customerId,
      this.productId,
      this.side = 'in',
      this.repository});

  final String? customerId;

  /// Barkoddan gelince eklenecek urun; [side]: in (musteriden alinan) | out (verilen).
  final String? productId;
  final String side;
  final ReturnRepository? repository;

  @override
  State<ExchangeFormPage> createState() => _ExchangeFormPageState();
}

class _ExchangeFormPageState extends State<ExchangeFormPage> {
  late final ReturnRepository _repo = widget.repository ?? ReturnRepository();

  bool _loading = true;
  String? _loadError;
  String? _customerName;
  Map<String, String> _warehouses = const {};
  List<Map<String, dynamic>> _accounts = const [];
  Map<String, double> _rates = const {};

  String? _customerId;
  List<Map<String, dynamic>> _orders = const [];
  String? _orderId;
  Map<String, dynamic>? _orderInfo;
  List<OrderItemLine> _orderLines = [];
  final List<FreeLine> _inLines = [];
  final List<FreeLine> _outLines = [];

  String? _warehouseId;
  DateTime _date = DateTime.now();
  final _noteC = TextEditingController();
  final _settle = SettleState();
  bool _submitting = false;
  bool _saved = false;

  /// Acilista barkoddan eklenen satir kullanicinin girdisi sayilmaz.
  int _initialLines = 0;

  @override
  void initState() {
    super.initState();
    _noteC.addListener(_onNote);
    _load();
  }

  void _onNote() => setState(() {});

  /// Siparis kalemlerine miktar/seri girildi mi (musteri/siparis degisirse silinir).
  bool get _orderEntries => _orderLines.any(
      (l) => l.qtyC.text.trim().isNotEmpty || l.serialC.text.trim().isNotEmpty);

  bool get _dirty =>
      !_saved &&
      (_orderEntries ||
          _inLines.length + _outLines.length > _initialLines ||
          _settle.enabled ||
          _noteC.text.trim().isNotEmpty);

  /// Siparis kalemlerine girilenler silinecekse once onay ister.
  Future<bool> _confirmClearOrderLines() async {
    if (!_orderEntries) return true;
    return confirmAction(context,
        title: context.l10n.returnsClearLinesTitle,
        message: context.l10n.returnsExchangeClearLinesMessage,
        confirmLabel: context.l10n.returnsClearLinesConfirm);
  }

  Future<void> _pickCustomer(String id, String name) async {
    if (id == _customerId) return;
    if (!await _confirmClearOrderLines() || !mounted) return;
    await _onCustomer(id, name: name);
  }

  Future<void> _pickOrder(String? id) async {
    if (id == _orderId) return;
    if (!await _confirmClearOrderLines() || !mounted) {
      setState(() {}); // dropdown eski secime donsun
      return;
    }
    await _onOrder(id);
  }

  /// Surekli okutma: okutulan urun [out] tarafina eklenir; ayni urun varsa
  /// miktar +1. Alinan tarafta secili siparisin kalemiyse kaleme yazilir.
  /// GS1 seri/parti varsa seri/lot alanina islenir.
  Future<void> _scan({required bool out}) async {
    final l10n = context.l10n;
    await showContinuousScanner(context,
        title: out ? l10n.returnsScanGivenTitle : l10n.returnsScanTakenTitle,
        onCode: (code) async {
      try {
        final prod = await _repo.productByBarcode(code);
        if (!mounted) return null;
        if (prod == null) {
          return l10n.returnsScanNoProduct(productBarcodeOf(code));
        }
        final pid = '${prod['id']}';
        String? err;
        setState(() => err = _applyScan(prod, pid, code, out: out));
        return err;
      } catch (e) {
        return apiErrorMessage(e);
      }
    });
  }

  String? _applyScan(Map<String, dynamic> prod, String pid, String code,
      {required bool out}) {
    TextEditingController qtyC;
    TextEditingController serialC;
    String tracking;
    final orderLine = out
        ? null
        : _orderLines
            .where((l) => l.returnable > 0 && l.matches(pid))
            .firstOrNull;
    if (orderLine != null) {
      qtyC = orderLine.qtyC;
      serialC = orderLine.serialC;
      tracking = orderLine.tracking;
      if (orderLine.isCategory) orderLine.productId ??= pid;
    } else {
      final list = out ? _outLines : _inLines;
      final ex = list.where((l) => '${l.product['id']}' == pid).firstOrNull;
      if (ex == null) {
        _addProduct(prod, out: out);
        final line = list.last;
        qtyC = line.qtyC;
        serialC = line.serialC;
        tracking = line.tracking;
        qtyC.text = '0';
      } else {
        qtyC = ex.qtyC;
        serialC = ex.serialC;
        tracking = ex.tracking;
      }
    }
    // Yalniz GS1 kodundaki seri/parti islenir (duz barkod urunun kendisidir).
    final gs1 = parseGs1(code);
    if (tracking == 'serial' && gs1?.serial != null) {
      final r = appendSerial(serialC.text, gs1!.serial!);
      if (r.error != null) return r.error;
      serialC.text = r.text;
    } else if (tracking == 'lot' &&
        serialC.text.trim().isEmpty &&
        gs1?.lot != null) {
      serialC.text = gs1!.lot!;
    }
    final cur = double.tryParse(unformatInput(qtyC.text)) ?? 0;
    qtyC.text = numToInput(cur + 1);
    return null;
  }

  @override
  void dispose() {
    for (final l in _orderLines) {
      l.dispose();
    }
    for (final l in [..._inLines, ..._outLines]) {
      l.dispose();
    }
    _noteC.dispose();
    _settle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait(
          [_repo.warehouseNames(activeOnly: true), _repo.cashAccounts()]);
      // initState'ten cagrilir: l10n ilk await'ten sonra okunur.
      if (!mounted) return;
      final l10n = context.l10n;
      Map<String, double> rates = const {};
      String? warn;
      try {
        rates = await _repo.latestRates();
      } catch (e) {
        // Kur yoksa dovizli urunun fiyati 0 gelir; kullanici uyarilir.
        warn = l10n.returnsRatesLoadError(apiErrorMessage(e));
      }
      Map<String, dynamic>? product;
      if (widget.productId != null) {
        product = await _repo.product(widget.productId!);
      }
      final cid = widget.customerId;
      String? name;
      if (cid != null) {
        try {
          name = '${(await _repo.partner(cid))['name'] ?? ''}';
        } catch (e) {
          // Secim id ile yapilir; ad alinamadiysa kullanici bilgilendirilir.
          name = l10n.returnsCustomer;
          warn ??= l10n.returnsCustomerLoadError(apiErrorMessage(e));
        }
      }
      if (!mounted) return;
      setState(() {
        _warehouses = res[0] as Map<String, String>;
        _accounts = res[1] as List<Map<String, dynamic>>;
        _rates = rates;
        _warehouseId = _warehouses.isNotEmpty ? _warehouses.keys.first : null;
        if (product != null) _addProduct(product, out: widget.side == 'out');
        _initialLines = _inLines.length + _outLines.length;
        _loading = false;
      });
      if (warn != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(warn)));
      }
      if (cid != null) await _onCustomer(cid, name: name);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = apiErrorMessage(e);
        });
      }
    }
  }

  String get _currency => (_orderInfo?['currency'] ?? 'TRY').toString();

  double _priceIn(Map<String, dynamic> p, String cur) {
    final price = (p['price'] as num?)?.toDouble() ?? 0;
    return convertPrice(
            price, (p['currency'] ?? 'TRY').toString(), cur, _rates) ??
        0;
  }

  void _addProduct(Map<String, dynamic> p, {required bool out}) {
    final line = FreeLine(p, out: out, unitPrice: _priceIn(p, _currency));
    (out ? _outLines : _inLines).add(line);
  }

  Future<void> _onCustomer(String? id, {String? name}) async {
    setState(() {
      _customerId = id;
      _customerName = name;
      _orders = const [];
      _setOrder(null, null, const []);
    });
    if (id == null) return;
    try {
      final orders = await _repo.returnableOrders(id);
      if (mounted && _customerId == id) setState(() => _orders = orders);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    }
  }

  void _setOrder(
      String? id, Map<String, dynamic>? info, List<OrderItemLine> lines) {
    final before = _currency;
    for (final l in _orderLines) {
      l.dispose();
    }
    _orderId = id;
    _orderInfo = info;
    _orderLines = lines;
    // Para birimi degistiyse serbest satirlarin fiyatlarini yeni birime cevir.
    if (_currency != before) {
      for (final l in [..._inLines, ..._outLines]) {
        l.priceC.text = numToInput(round2(_priceIn(l.product, _currency)));
      }
    }
  }

  Future<void> _onOrder(String? id) async {
    if (id == null) return setState(() => _setOrder(null, null, const []));
    try {
      final r = await _repo.returnable(id);
      if (!mounted) return;
      final lines = [
        for (final it in (r['items'] as List? ?? const []))
          OrderItemLine(Map<String, dynamic>.from(it as Map))..autoPick(),
      ];
      final pid = widget.side == 'in' ? widget.productId : null;
      if (pid != null) {
        // Barkoddaki urun siparisin kalemiyse serbest satir yerine kalemden al.
        final match =
            lines.where((l) => l.returnable > 0 && l.matches(pid)).firstOrNull;
        if (match != null) {
          match.qtyC.text = '1';
          if (match.isCategory) match.productId = pid;
          _inLines.removeWhere((l) => '${l.product['id']}' == pid);
        }
      }
      setState(() {
        _setOrder(id, Map<String, dynamic>.from(r['order'] as Map), lines);
        final wid = _orderInfo?['warehouse_id']?.toString();
        if (wid != null && _warehouses.containsKey(wid)) _warehouseId = wid;
      });
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    }
  }

  Future<void> _pick({required bool out}) async {
    final picked = await showProductPicker(
      context,
      title: out
          ? context.l10n.returnsPickGivenTitle
          : context.l10n.returnsPickTakenTitle,
      customerId: _customerId,
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      for (final p in picked) {
        _addProduct(p, out: out);
      }
    });
  }

  List<OrderItemLine> get _pickedOrderLines => [
        for (final l in _orderLines)
          if (l.qty > 0) l
      ];
  ReturnTotals get _totals => returnTotals([
        for (final l in _pickedOrderLines)
          ReturnLineValue(out: false, total: l.total),
        for (final l in _inLines) ReturnLineValue(out: false, total: l.total),
        for (final l in _outLines) ReturnLineValue(out: true, total: l.total),
      ]);
  double get _open => (_orderInfo?['open_amount'] as num?)?.toDouble() ?? 0;
  double get _credit =>
      _orderId == null ? 0 : orderCreditPreview(_totals.net, _open);
  double get _max => maxSettle(_totals.net, _credit);

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _submit() async {
    final l10n = context.l10n;
    if (_customerId == null) return _snack(l10n.returnsPickCustomer);
    final orderLines = _pickedOrderLines;
    if (orderLines.isEmpty && _inLines.isEmpty) {
      return _snack(l10n.returnsAddTakenProduct);
    }
    if (_outLines.isEmpty) return _snack(l10n.returnsAddGivenProduct);
    for (final l in orderLines) {
      if (l.error != null) {
        return _snack(l10n.returnsLineError(l.name, l.error!));
      }
      if (l.isCategory && l.productId == null) {
        return _snack(l10n.returnsLinePickTaken(l.name));
      }
    }
    for (final l in [..._inLines, ..._outLines]) {
      if (l.qty <= 0) return _snack(l10n.returnsLineEnterQty(l.name));
      if (l.out &&
          l.tracking == 'serial' &&
          serialsFromText(l.serialC.text, 'serial', l.qty).length != l.qty) {
        return _snack(l10n.returnsLineSerialEach(l.name));
      }
      if (l.out && l.tracking == 'lot' && l.serialC.text.trim().isEmpty) {
        return _snack(l10n.returnsLineEnterLot(l.name));
      }
    }
    if (_warehouseId == null) return _snack(l10n.returnsPickWarehouse);
    if (_settle.enabled && _max > 0) {
      if (_settle.amount <= 0) return _snack(l10n.returnsEnterAmount);
      if (_settle.amount > _max + 0.005) {
        return _snack(
            l10n.returnsSettleTooMuch(money(_max, currency: _currency)));
      }
      if (_settle.accountId == null) return _snack(l10n.returnsPickCash);
    }
    final body = <String, dynamic>{
      'kind': 'exchange',
      'customer_id': _customerId,
      if (_orderId != null) 'order_id': _orderId,
      'warehouse_id': _warehouseId,
      'return_date': returnDateParam(_date),
      if (_orderId == null) 'currency': _currency,
      if (_noteC.text.trim().isNotEmpty) 'note': _noteC.text.trim(),
      'lines': [
        for (final l in orderLines) l.toJson(),
        for (final l in _inLines) l.toJson(),
        for (final l in _outLines) l.toJson(),
      ],
      if (_settle.enabled && _max > 0) ...{
        'settle_amount': _settle.amount,
        'settle_account_id': _settle.accountId,
        'settle_method': _settle.method,
      },
    };
    setState(() => _submitting = true);
    try {
      // Verilen satirda SKT'si gecmis parti varsa kullanici onayi istenir.
      final r = await runWithExpiredConfirm(context,
          (allow) => _repo.create({...body, if (allow) 'allow_expired': true}));
      if (!mounted) return;
      if (r == null) return setState(() => _submitting = false);
      setState(() => _saved = true);
      _snack(l10n
          .returnsSaved('${r['code'] ?? l10n.returnsExchangeSavedFallback}'));
      context.goReturnDetail('${r['id']}');
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      return Scaffold(
        body: HanioError(
          message: _loadError,
          onRetry: () {
            setState(() {
              _loading = true;
              _loadError = null;
            });
            _load();
          },
        ),
      );
    }
    return UnsavedChangesGuard(
      dirty: _dirty,
      child: Scaffold(
        body: Column(children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: _form(context)),
            ),
          ),
          _footer(context),
        ]),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final p = context.palette;
    final net = _totals.net;
    final cur = _currency;
    final l10n = context.l10n;
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          HanioSectionCard(
            label: l10n.returnsCustomer,
            child: Column(children: [
              HanioField(
                label: l10n.returnsCustomer,
                child: PartnerPickerField(
                  key: const ValueKey('customer'),
                  name: _customerName,
                  search: (q) => _repo.searchPartners(q: q),
                  onPicked: (m) =>
                      _pickCustomer('${m['id']}', '${m['name'] ?? ''}'),
                ),
              ),
              if (_customerId != null && _orders.isNotEmpty) ...[
                const SizedBox(height: 12),
                HanioField(
                  label: l10n.returnsRelatedOrder,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('order-$_customerId-$_orderId'),
                    initialValue: _orderId,
                    isExpanded: true,
                    style: context.type.body,
                    icon: Icon(Icons.expand_more,
                        size: 20, color: context.palette.ink3),
                    decoration: const InputDecoration(isDense: true),
                    items: [
                      DropdownMenuItem<String?>(
                          value: null, child: Text(l10n.returnsNoOrder)),
                      for (final o in _orders)
                        DropdownMenuItem<String?>(
                          value: '${o['id']}',
                          child: Text(
                            '${(o['code'] ?? '').toString().isEmpty ? l10n.returnsOrder : o['code']} · '
                            '${dayText(o['order_date'])}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _pickOrder,
                  ),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: l10n.returnsSectionTakenFromCustomer,
            action: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                key: const ValueKey('scan-in'),
                tooltip: l10n.returnsScanBarcodeTooltip,
                icon: const Icon(Icons.qr_code_scanner, size: 20),
                onPressed: () => _scan(out: false),
              ),
              TextButton.icon(
                key: const ValueKey('add-in'),
                onPressed: () => _pick(out: false),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.returnsAddProduct),
              ),
            ]),
            child: Column(children: [
              for (final l in _orderLines)
                OrderItemLineCard(
                    line: l, currency: cur, onChanged: () => setState(() {})),
              for (final l in _inLines)
                FreeLineCard(
                  line: l,
                  currency: cur,
                  onChanged: () => setState(() {}),
                  onRemove: () => setState(() => _inLines.remove(l..dispose())),
                ),
              if (_orderLines.isEmpty && _inLines.isEmpty)
                Text(
                    _orders.isNotEmpty
                        ? l10n.returnsAddTakenOrOrderHint
                        : l10n.returnsAddTakenHint,
                    style: context.type.bodySm.copyWith(color: p.ink3)),
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: l10n.returnsSectionGivenToCustomer,
            action: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                key: const ValueKey('scan-out'),
                tooltip: l10n.returnsScanBarcodeTooltip,
                icon: const Icon(Icons.qr_code_scanner, size: 20),
                onPressed: () => _scan(out: true),
              ),
              TextButton.icon(
                key: const ValueKey('add-out'),
                onPressed: () => _pick(out: true),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.returnsAddProduct),
              ),
            ]),
            child: Column(children: [
              for (final l in _outLines)
                FreeLineCard(
                  line: l,
                  currency: cur,
                  onChanged: () => setState(() {}),
                  onRemove: () =>
                      setState(() => _outLines.remove(l..dispose())),
                ),
              if (_outLines.isEmpty)
                Text(l10n.returnsAddGivenHint,
                    style: context.type.bodySm.copyWith(color: p.ink3)),
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: l10n.returnsSectionWarehouseDetails,
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: HanioField(
                    label: l10n.returnsWarehouse,
                    child: DropdownButtonFormField<String>(
                      initialValue: _warehouseId,
                      isExpanded: true,
                      style: context.type.body,
                      icon: Icon(Icons.expand_more,
                          size: 20, color: context.palette.ink3),
                      decoration: const InputDecoration(isDense: true),
                      items: [
                        for (final e in _warehouses.entries)
                          DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value,
                                  maxLines: 1, overflow: TextOverflow.ellipsis))
                      ],
                      onChanged: (v) => setState(() => _warehouseId = v),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                    child: HanioField(
                        label: l10n.returnsDate,
                        child: DateField(
                            value: _date,
                            onChanged: (d) => setState(() => _date = d)))),
              ]),
              const SizedBox(height: 12),
              HanioField(
                label: l10n.returnsNote,
                child: TextField(
                    controller: _noteC,
                    maxLines: 2,
                    decoration: InputDecoration(
                        hintText: l10n.returnsOptional, isDense: true)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: l10n.returnsPriceDiff,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              summaryRow(context, l10n.returnsTakenProducts,
                  money(_totals.returned, currency: cur)),
              summaryRow(context, l10n.returnsGivenProducts,
                  money(_totals.given, currency: cur)),
              const Divider(),
              summaryRow(
                context,
                net > 0
                    ? l10n.returnsCustomerPays
                    : (net < 0
                        ? l10n.returnsRefundToCustomer
                        : l10n.returnsNoDiff),
                money(net.abs(), currency: cur),
                strong: true,
                color: net > 0 ? p.accentInk : p.primaryInk,
              ),
              if (net < 0 && _credit > 0)
                summaryRow(context, l10n.returnsDeductFromOrderDebt,
                    money(_credit, currency: cur)),
              if (_max > 0) ...[
                const SizedBox(height: 6),
                SettleSection(
                  state: _settle,
                  accounts: _accounts,
                  max: _max,
                  incoming: net > 0,
                  currency: cur,
                  onChanged: () => setState(() {}),
                ),
              ],
            ]),
          ),
        ]);
  }

  Widget _footer(BuildContext context) {
    final p = context.palette;
    final net = _totals.net;
    final l10n = context.l10n;
    return HanioBottomBar(
      child: Row(children: [
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    net > 0
                        ? l10n.returnsCustomerPays
                        : (net < 0
                            ? l10n.returnsRefundToCustomer
                            : l10n.returnsPriceDiff),
                    style: context.type.caption),
                const SizedBox(height: 2),
                Text(money(net.abs(), currency: _currency),
                    style: context.type.kpi
                        .copyWith(color: net > 0 ? p.accentInk : p.primaryInk)),
              ]),
        ),
        // leave() guard'i bulsun diye guard'in altindaki context.
        Builder(
            builder: (ctx) => OutlinedButton(
                onPressed: () =>
                    UnsavedChangesGuard.leave(ctx, fallback: context.goReturns),
                child: Text(l10n.commonCancelForm))),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('save-exchange'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(l10n.commonSave),
        ),
      ]),
    );
  }
}
