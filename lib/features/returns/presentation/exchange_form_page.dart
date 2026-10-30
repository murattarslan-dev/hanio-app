import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../bundles/bundles_module.dart' show showProductPicker;
import '../data/return_repository.dart';
import '../logic/return_math.dart';
import '../returns_module.dart';
import '../../../core/widgets/expired_lot_confirm.dart';
import '../../../core/widgets/partner_picker.dart';
import 'widgets/return_form_parts.dart';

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

  @override
  void initState() {
    super.initState();
    _load();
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
      Map<String, double> rates = const {};
      try {
        rates = await _repo.latestRates();
      } catch (_) {}
      Map<String, dynamic>? product;
      if (widget.productId != null) {
        product = await _repo.product(widget.productId!);
      }
      final cid = widget.customerId;
      String? name;
      if (cid != null) {
        try {
          name = '${(await _repo.partner(cid))['name'] ?? ''}';
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _warehouses = res[0] as Map<String, String>;
        _accounts = res[1] as List<Map<String, dynamic>>;
        _rates = rates;
        _warehouseId = _warehouses.isNotEmpty ? _warehouses.keys.first : null;
        if (product != null) _addProduct(product, out: widget.side == 'out');
        _loading = false;
      });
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
      title: out ? 'Verilen ürün' : 'Alınan ürün',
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
    if (_customerId == null) return _snack('Müşteri seçin');
    final orderLines = _pickedOrderLines;
    if (orderLines.isEmpty && _inLines.isEmpty) {
      return _snack('Müşteriden alınan ürünü ekleyin');
    }
    if (_outLines.isEmpty) return _snack('Müşteriye verilen ürünü ekleyin');
    for (final l in orderLines) {
      if (l.error != null) return _snack('${l.name}: ${l.error}');
      if (l.isCategory && l.productId == null) {
        return _snack('${l.name}: alınan ürünü seçin');
      }
    }
    for (final l in [..._inLines, ..._outLines]) {
      if (l.qty <= 0) return _snack('${l.name}: miktar girin');
      if (l.out &&
          l.tracking == 'serial' &&
          serialsFromText(l.serialC.text, 'serial', l.qty).length != l.qty) {
        return _snack('${l.name}: her adet için seri no girin');
      }
      if (l.out && l.tracking == 'lot' && l.serialC.text.trim().isEmpty) {
        return _snack('${l.name}: lot no girin');
      }
    }
    if (_warehouseId == null) return _snack('Depo seçin');
    if (_settle.enabled && _max > 0) {
      if (_settle.amount <= 0) return _snack('Tutar girin');
      if (_settle.amount > _max + 0.005) {
        return _snack(
            'Kasaya en fazla ${money(_max, currency: _currency)} işlenebilir');
      }
      if (_settle.accountId == null) return _snack('Kasa seçin');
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
      _snack('${r['code'] ?? 'Değişim'} kaydedildi');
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
    return Scaffold(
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
    );
  }

  Widget _form(BuildContext context) {
    final p = context.palette;
    final net = _totals.net;
    final cur = _currency;
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          HanioSectionCard(
            label: 'Müşteri',
            child: Column(children: [
              HanioField(
                label: 'Müşteri',
                child: PartnerPickerField(
                  key: const ValueKey('customer'),
                  name: _customerName,
                  search: (q) => _repo.searchPartners(q: q),
                  onPicked: (m) =>
                      _onCustomer('${m['id']}', name: '${m['name'] ?? ''}'),
                ),
              ),
              if (_customerId != null && _orders.isNotEmpty) ...[
                const SizedBox(height: 12),
                HanioField(
                  label: 'İlgili sipariş (opsiyonel)',
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('order-$_customerId'),
                    initialValue: _orderId,
                    isExpanded: true,
                    style: TextStyle(
                        fontSize: 14, color: context.palette.onSurface),
                    icon: Icon(Icons.expand_more,
                        size: 20, color: context.palette.ink3),
                    decoration: const InputDecoration(isDense: true),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('Siparişsiz')),
                      for (final o in _orders)
                        DropdownMenuItem<String?>(
                          value: '${o['id']}',
                          child: Text(
                            '${(o['code'] ?? '').toString().isEmpty ? 'Sipariş' : o['code']} · '
                            '${(o['order_date'] ?? '').toString().split('T').first}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _onOrder,
                  ),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: 'Müşteriden alınan',
            action: TextButton.icon(
              key: const ValueKey('add-in'),
              onPressed: () => _pick(out: false),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Ürün ekle'),
            ),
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
                    'Geri alınan ürünü ekleyin${_orders.isNotEmpty ? ' ya da sipariş seçin' : ''}.',
                    style: TextStyle(fontSize: 13, color: p.ink3)),
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: 'Müşteriye verilen',
            action: TextButton.icon(
              key: const ValueKey('add-out'),
              onPressed: () => _pick(out: true),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Ürün ekle'),
            ),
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
                Text('Yerine verilen ürünü ekleyin.',
                    style: TextStyle(fontSize: 13, color: p.ink3)),
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: 'Depo ve ayrıntı',
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: HanioField(
                    label: 'Depo',
                    child: DropdownButtonFormField<String>(
                      initialValue: _warehouseId,
                      isExpanded: true,
                      style: TextStyle(
                          fontSize: 14, color: context.palette.onSurface),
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
                        label: 'Tarih',
                        child: DateField(
                            value: _date,
                            onChanged: (d) => setState(() => _date = d)))),
              ]),
              const SizedBox(height: 12),
              HanioField(
                label: 'Not',
                child: TextField(
                    controller: _noteC,
                    maxLines: 2,
                    decoration: const InputDecoration(
                        hintText: 'Opsiyonel', isDense: true)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          HanioSectionCard(
            label: 'Fiyat farkı',
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              summaryRow(context, 'Alınan ürünler',
                  money(_totals.returned, currency: cur)),
              summaryRow(context, 'Verilen ürünler',
                  money(_totals.given, currency: cur)),
              const Divider(),
              summaryRow(
                context,
                net > 0
                    ? 'Müşteri öder'
                    : (net < 0 ? 'Müşteriye iade' : 'Fark yok'),
                money(net.abs(), currency: cur),
                strong: true,
                color: net > 0 ? p.accentInk : p.primaryInk,
              ),
              if (net < 0 && _credit > 0)
                summaryRow(context, 'Siparişin açık borcundan düşülecek',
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
    return HanioBottomBar(
      child: Row(children: [
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    net > 0
                        ? 'Müşteri öder'
                        : (net < 0 ? 'Müşteriye iade' : 'Fiyat farkı'),
                    style: TextStyle(color: p.ink3, fontSize: 12)),
                const SizedBox(height: 2),
                Text(money(net.abs(), currency: _currency),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: net > 0 ? p.accentInk : p.primaryInk)),
              ]),
        ),
        OutlinedButton(
            onPressed: () => context.goReturns(), child: const Text('İptal')),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('save-exchange'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ]),
    );
  }
}
