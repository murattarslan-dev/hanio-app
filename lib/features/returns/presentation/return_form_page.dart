import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../data/return_repository.dart';
import '../logic/return_math.dart';
import '../returns_module.dart';
import '../../../core/widgets/partner_picker.dart';
import 'widgets/return_form_parts.dart';

/// Iade olustur: partner -> siparis -> iade edilen kalemler (miktar teslim
/// edilen - iade edilenle sinirli) -> depo -> para iadesi.
///
/// Satis iadesi: tutar once siparisin acik borcundan duser; kalan kisim
/// istenirse kasadan musteriye iade edilir, edilmezse carida alacak kalir.
/// Alis iadesi: urun tedarikciye doner (stok cikar), borcumuz azalir; kalan
/// kismi tedarikci oderse kasaya tahsil edilir.
class ReturnFormPage extends StatefulWidget {
  const ReturnFormPage(
      {super.key,
      this.customerId,
      this.orderId,
      this.productId,
      this.direction = 'sale',
      this.repository});

  /// sale (musteri iadesi) | purchase (tedarikciye alis iadesi).
  final String direction;

  /// On secimler (siparis detayindan / barkoddan gelince).
  final String? customerId;
  final String? orderId;
  final String? productId;

  /// Verilmezse API'ye giden [ReturnRepository] (testte mock).
  final ReturnRepository? repository;

  @override
  State<ReturnFormPage> createState() => _ReturnFormPageState();
}

class _ReturnFormPageState extends State<ReturnFormPage> {
  late final ReturnRepository _repo = widget.repository ?? ReturnRepository();

  bool _loading = true;
  String? _loadError;
  late String _direction = widget.direction == 'purchase' ? 'purchase' : 'sale';
  String? _customerName;
  Map<String, String> _warehouses = const {};
  List<Map<String, dynamic>> _accounts = const [];

  String? _customerId;
  List<Map<String, dynamic>> _orders = const [];
  bool _loadingOrders = false;
  String? _orderId;
  Map<String, dynamic>? _orderInfo;
  List<OrderItemLine> _lines = [];
  bool _loadingItems = false;

  String? _warehouseId;
  DateTime _date = DateTime.now();
  String? _reason;
  final _noteC = TextEditingController();
  final _settle = SettleState();
  bool _submitting = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _noteC.addListener(_onNote);
    _load();
  }

  void _onNote() => setState(() {});

  /// Satirlara miktar/seri girildi mi (yon/partner/siparis degisirse silinir).
  bool get _hasEntries => _lines.any(
      (l) => l.qtyC.text.trim().isNotEmpty || l.serialC.text.trim().isNotEmpty);

  bool get _dirty =>
      !_saved &&
      (_hasEntries ||
          _reason != null ||
          _settle.enabled ||
          _noteC.text.trim().isNotEmpty);

  /// Girilen satirlar silinecekse once onay ister.
  Future<bool> _confirmClearLines() async {
    if (!_hasEntries) return true;
    return confirmAction(context,
        title: 'Girilen satırlar silinsin mi?',
        message:
            'Seçim değişince girdiğin iade miktarları ve seri/lot numaraları silinir.',
        confirmLabel: 'Değiştir');
  }

  @override
  void dispose() {
    for (final l in _lines) {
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
      final cid = widget.customerId;
      String? name;
      String? warn;
      if (cid != null) {
        try {
          name = '${(await _repo.partner(cid))['name'] ?? ''}';
        } catch (e) {
          // Secim id ile yapilir; ad alinamadiysa kullanici bilgilendirilir.
          name = 'Müşteri';
          warn = 'Müşteri bilgisi alınamadı: ${apiErrorMessage(e)}';
        }
      }
      if (!mounted) return;
      setState(() {
        _warehouses = res[0] as Map<String, String>;
        _accounts = res[1] as List<Map<String, dynamic>>;
        _loading = false;
      });
      if (warn != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(warn)));
      }
      if (cid != null) {
        await _onCustomer(cid, name: name, selectOrder: widget.orderId);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = apiErrorMessage(e);
        });
      }
    }
  }

  bool get _purchase => _direction == 'purchase';
  String get _partnerLabel => _purchase ? 'Tedarikçi' : 'Müşteri';

  Future<void> _setDirection(String d) async {
    if (d == _direction) return;
    if (!await _confirmClearLines() || !mounted) return;
    setState(() => _direction = d);
    _onCustomer(null);
  }

  Future<void> _pickCustomer(String id, String name) async {
    if (id == _customerId) return;
    if (!await _confirmClearLines() || !mounted) return;
    await _onCustomer(id, name: name);
  }

  Future<void> _pickOrder(String? id) async {
    if (id == _orderId) return;
    if (!await _confirmClearLines() || !mounted) {
      // Dropdown eski secime donsun.
      setState(() {});
      return;
    }
    await _onOrder(id);
  }

  Future<void> _onCustomer(String? id,
      {String? name, String? selectOrder}) async {
    setState(() {
      _customerId = id;
      _customerName = name;
      _orders = const [];
      _orderId = null;
      _orderInfo = null;
      _clearLines();
      _loadingOrders = id != null;
    });
    if (id == null) return;
    try {
      final orders = await _repo.returnableOrders(id,
          productId: widget.productId, direction: _direction);
      if (!mounted || _customerId != id) return;
      setState(() {
        _orders = orders;
        _loadingOrders = false;
      });
      final pick =
          selectOrder ?? (orders.length == 1 ? '${orders.first['id']}' : null);
      if (pick != null && orders.any((o) => '${o['id']}' == pick)) {
        await _onOrder(pick);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingOrders = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  void _clearLines() {
    for (final l in _lines) {
      l.dispose();
    }
    _lines = [];
  }

  Future<void> _onOrder(String? id) async {
    setState(() {
      _orderId = id;
      _orderInfo = null;
      _clearLines();
      _loadingItems = id != null;
    });
    if (id == null) return;
    try {
      final r = await _repo.returnable(id);
      if (!mounted || _orderId != id) return;
      final order = Map<String, dynamic>.from(r['order'] as Map);
      final lines = [
        for (final it in (r['items'] as List? ?? const []))
          OrderItemLine(Map<String, dynamic>.from(it as Map))..autoPick(),
      ];
      // Barkoddan gelindiyse okutulan urunun kalemine 1 adet yaz.
      final pid = widget.productId;
      if (pid != null) {
        for (final l in lines) {
          if (l.returnable > 0 && l.matches(pid)) {
            l.qtyC.text = '1';
            if (l.isCategory) l.productId = pid;
            break;
          }
        }
      }
      setState(() {
        _orderInfo = order;
        _lines = lines;
        _loadingItems = false;
        final wid = order['warehouse_id']?.toString();
        _warehouseId ??= (wid != null && _warehouses.containsKey(wid))
            ? wid
            : (_warehouses.isNotEmpty ? _warehouses.keys.first : null);
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingItems = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  String get _currency => (_orderInfo?['currency'] ?? 'TRY').toString();
  double get _open => (_orderInfo?['open_amount'] as num?)?.toDouble() ?? 0;
  List<OrderItemLine> get _picked => [
        for (final l in _lines)
          if (l.qty > 0) l
      ];
  ReturnTotals get _totals => returnTotals(
      [for (final l in _picked) ReturnLineValue(out: false, total: l.total)]);
  double get _credit => orderCreditPreview(_totals.net, _open);
  double get _max => maxSettle(_totals.net, _credit);

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _submit() async {
    if (_customerId == null) return _snack('$_partnerLabel seçin');
    if (_orderId == null) return _snack('Sipariş seçin');
    final picked = _picked;
    if (picked.isEmpty) return _snack('İade edilecek miktar girin');
    for (final l in picked) {
      if (l.error != null) return _snack('${l.name}: ${l.error}');
      if (l.isCategory && l.productId == null) {
        return _snack('${l.name}: iade edilen ürünü seçin');
      }
    }
    if (_warehouseId == null) return _snack('Depo seçin');
    if (_settle.enabled) {
      if (_settle.amount <= 0) return _snack('Tutar girin');
      if (_settle.amount > _max + 0.005) {
        return _snack(
            'Kasaya en fazla ${money(_max, currency: _currency)} işlenebilir');
      }
      if (_settle.accountId == null) return _snack('Kasa seçin');
    }
    final body = <String, dynamic>{
      'kind': 'return',
      'customer_id': _customerId,
      'order_id': _orderId,
      'warehouse_id': _warehouseId,
      'return_date': returnDateParam(_date),
      if (_reason != null) 'reason': _reason,
      if (_noteC.text.trim().isNotEmpty) 'note': _noteC.text.trim(),
      'lines': [for (final l in picked) l.toJson()],
      if (_settle.enabled) ...{
        'settle_amount': _settle.amount,
        'settle_account_id': _settle.accountId,
        'settle_method': _settle.method,
      },
    };
    setState(() => _submitting = true);
    try {
      final r = await _repo.create(body);
      if (!mounted) return;
      setState(() => _saved = true);
      _snack('${r['code'] ?? 'İade'} kaydedildi');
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
      return Scaffold(body: HanioError(message: _loadError, onRetry: _retry));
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

  void _retry() {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    _load();
  }

  Widget _form(BuildContext context) {
    final p = context.palette;
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // Siparisten gelindiyse yon siparise gore sabittir.
          if (widget.orderId == null) ...[
            Row(children: [
              Expanded(
                child: choiceSegment(context, Icons.south_west, 'Satış iadesi',
                    !_purchase, () => _setDirection('sale'),
                    key: const ValueKey('dir-sale')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: choiceSegment(context, Icons.north_east, 'Alış iadesi',
                    _purchase, () => _setDirection('purchase'),
                    key: const ValueKey('dir-purchase')),
              ),
            ]),
            const SizedBox(height: 12),
          ],
          HanioSectionCard(
            label: '$_partnerLabel ve sipariş',
            child: Column(children: [
              HanioField(
                label: _partnerLabel,
                child: PartnerPickerField(
                  key: const ValueKey('customer'),
                  name: _customerName,
                  title: '$_partnerLabel seç',
                  search: (q) => _repo.searchPartners(
                      q: q, role: _purchase ? 'supplier' : 'customer'),
                  onPicked: (m) =>
                      _pickCustomer('${m['id']}', '${m['name'] ?? ''}'),
                ),
              ),
              if (_customerId != null) ...[
                const SizedBox(height: 12),
                if (_loadingOrders)
                  const LinearProgressIndicator()
                else if (_orders.isEmpty)
                  infoBox(
                      context,
                      _purchase
                          ? 'Bu tedarikçiden teslim alınmış, iade edilebilir bir alış siparişi yok.'
                          : widget.productId != null
                              ? 'Bu müşteriye okutulan ürünün teslim edildiği, iade edilebilir bir sipariş yok.'
                              : 'Bu müşterinin iade edilebilir (teslim edilmiş) siparişi yok.')
                else
                  HanioField(
                    label: 'Sipariş',
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('order-$_customerId-$_orderId'),
                      initialValue: _orderId,
                      isExpanded: true,
                      style: context.type.body,
                      icon: Icon(Icons.expand_more,
                          size: 20, color: context.palette.ink3),
                      decoration: const InputDecoration(
                          hintText: 'Seçin…', isDense: true),
                      items: [
                        for (final o in _orders)
                          DropdownMenuItem(
                            value: '${o['id']}',
                            child: Text(
                              '${(o['code'] ?? '').toString().isEmpty ? 'Sipariş' : o['code']} · '
                              '${dayText(o['order_date'])} · '
                              '${money(o['grand_total'], currency: (o['currency'] ?? '').toString())}',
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
          if (_orderId != null) ...[
            const SizedBox(height: 12),
            HanioSectionCard(
              label: _purchase
                  ? 'Tedarikçiye iade edilen ürünler'
                  : 'İade edilen ürünler',
              child: _loadingItems
                  ? const LinearProgressIndicator()
                  : Column(children: [
                      for (final l in _lines)
                        OrderItemLineCard(
                            line: l,
                            currency: _currency,
                            onChanged: () => setState(() {})),
                      if (_lines.isNotEmpty &&
                          _lines.every((l) => l.returnable <= 0))
                        infoBox(context,
                            'Bu siparişte iade edilebilecek teslim edilmiş ürün kalmamış.'),
                    ]),
            ),
            const SizedBox(height: 12),
            HanioSectionCard(
              label: 'Depo ve ayrıntı',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: HanioField(
                          label: _purchase ? 'Çıktığı depo' : 'Girdiği depo',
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
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis))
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
                                onChanged: (d) => setState(() => _date = d))),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    HanioField(
                      label: 'Neden',
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final r in returnReasons)
                          choicePill(
                              context,
                              r,
                              _reason == r,
                              () => setState(
                                  () => _reason = _reason == r ? null : r)),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    HanioField(
                      label: 'Not',
                      child: TextField(
                          controller: _noteC,
                          maxLines: 2,
                          decoration: const InputDecoration(
                              hintText: 'İsteğe bağlı', isDense: true)),
                    ),
                  ]),
            ),
            const SizedBox(height: 12),
            HanioSectionCard(
              label: 'Para iadesi',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    summaryRow(context, 'İade tutarı (KDV dahil)',
                        money(_totals.returned, currency: _currency),
                        strong: true),
                    summaryRow(
                        context,
                        _purchase
                            ? 'Tedarikçiye borcumuzdan düşülecek'
                            : 'Siparişin açık borcundan düşülecek',
                        money(_credit, currency: _currency),
                        color: p.primaryInk),
                    summaryRow(
                        context,
                        _purchase
                            ? 'Kalan (tedarikçiden alınacak)'
                            : 'Kalan (iade edilebilir)',
                        money(_max, currency: _currency)),
                    const SizedBox(height: 6),
                    if (_totals.returned > 0 && _max <= 0)
                      infoBox(
                          context,
                          _purchase
                              ? 'Tutarın tamamı tedarikçiye olan sipariş borcundan düşülecek.'
                              : 'Tutarın tamamı siparişin açık borcundan düşülecek; para iadesi gerekmez.')
                    else if (_max > 0)
                      SettleSection(
                        state: _settle,
                        accounts: _accounts,
                        max: _max,
                        incoming: _purchase,
                        currency: _currency,
                        title: _purchase
                            ? 'Tedarikçiden para iadesini kasaya al'
                            : null,
                        subtitle: _purchase
                            ? 'Kapatılırsa tutar tedarikçinin carisinde alacağımız olarak kalır.'
                            : null,
                        onChanged: () => setState(() {}),
                      ),
                  ]),
            ),
          ],
        ]);
  }

  Widget _footer(BuildContext context) {
    final p = context.palette;
    return HanioBottomBar(
      child: Row(children: [
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('İade tutarı', style: context.type.caption),
                const SizedBox(height: 2),
                Text(money(_totals.returned, currency: _currency),
                    style: context.type.kpi.copyWith(color: p.primaryInk)),
              ]),
        ),
        // leave() guard'i bulsun diye guard'in altindaki context.
        Builder(
            builder: (ctx) => OutlinedButton(
                onPressed: () =>
                    UnsavedChangesGuard.leave(ctx, fallback: context.goReturns),
                child: const Text('Vazgeç'))),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('save-return'),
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
