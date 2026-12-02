import 'package:material_ui/material_ui.dart';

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
import '../../../l10n/l10n.dart';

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
        title: context.l10n.returnsClearLinesTitle,
        message: context.l10n.returnsClearLinesMessage,
        confirmLabel: context.l10n.returnsClearLinesConfirm);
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
          if (!mounted) return;
          name = context.l10n.returnsCustomer;
          warn = context.l10n.returnsCustomerLoadError(apiErrorMessage(e));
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
  String get _partnerLabel =>
      _purchase ? context.l10n.returnsSupplier : context.l10n.returnsCustomer;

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
    final l10n = context.l10n;
    if (_customerId == null) {
      return _snack(l10n.returnsPickPartner(_partnerLabel));
    }
    if (_orderId == null) return _snack(l10n.returnsPickOrder);
    final picked = _picked;
    if (picked.isEmpty) return _snack(l10n.returnsEnterQty);
    for (final l in picked) {
      if (l.error != null) {
        return _snack(l10n.returnsLineError(l.name, l.error!));
      }
      if (l.isCategory && l.productId == null) {
        return _snack(l10n.returnsLinePickProduct(l.name));
      }
    }
    if (_warehouseId == null) return _snack(l10n.returnsPickWarehouse);
    if (_settle.enabled) {
      if (_settle.amount <= 0) return _snack(l10n.returnsEnterAmount);
      if (_settle.amount > _max + 0.005) {
        return _snack(
            l10n.returnsSettleTooMuch(money(_max, currency: _currency)));
      }
      if (_settle.accountId == null) return _snack(l10n.returnsPickCash);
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
      _snack(l10n.returnsSaved('${r['code'] ?? l10n.returnsSavedFallback}'));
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
    final l10n = context.l10n;
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // Siparisten gelindiyse yon siparise gore sabittir.
          if (widget.orderId == null) ...[
            Row(children: [
              Expanded(
                child: choiceSegment(
                    context,
                    Icons.south_west,
                    l10n.returnsDirSale,
                    !_purchase,
                    () => _setDirection('sale'),
                    key: const ValueKey('dir-sale')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: choiceSegment(
                    context,
                    Icons.north_east,
                    l10n.returnsDirPurchase,
                    _purchase,
                    () => _setDirection('purchase'),
                    key: const ValueKey('dir-purchase')),
              ),
            ]),
            const SizedBox(height: 12),
          ],
          HanioSectionCard(
            label: l10n.returnsPartnerAndOrder(_partnerLabel),
            child: Column(children: [
              HanioField(
                label: _partnerLabel,
                child: PartnerPickerField(
                  key: const ValueKey('customer'),
                  name: _customerName,
                  title: l10n.returnsPickPartnerTitle(_partnerLabel),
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
                          ? l10n.returnsNoPurchaseOrders
                          : widget.productId != null
                              ? l10n.returnsNoOrdersForScanned
                              : l10n.returnsNoOrders)
                else
                  HanioField(
                    label: l10n.returnsOrder,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('order-$_customerId-$_orderId'),
                      initialValue: _orderId,
                      isExpanded: true,
                      style: context.type.body,
                      icon: Icon(Icons.expand_more,
                          size: 20, color: context.palette.ink3),
                      decoration: InputDecoration(
                          hintText: l10n.returnsSelectHint, isDense: true),
                      items: [
                        for (final o in _orders)
                          DropdownMenuItem(
                            value: '${o['id']}',
                            child: Text(
                              '${(o['code'] ?? '').toString().isEmpty ? l10n.returnsOrder : o['code']} · '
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
                  ? l10n.returnsSectionSupplierProducts
                  : l10n.returnsSectionReturnedProducts,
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
                        infoBox(context, l10n.returnsNothingReturnable),
                    ]),
            ),
            const SizedBox(height: 12),
            HanioSectionCard(
              label: l10n.returnsSectionWarehouseDetails,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: HanioField(
                          label: _purchase
                              ? l10n.returnsWarehouseOut
                              : l10n.returnsWarehouseIn,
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
                            label: l10n.returnsDate,
                            child: DateField(
                                value: _date,
                                onChanged: (d) => setState(() => _date = d))),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    HanioField(
                      label: l10n.returnsReason,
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
              label: l10n.returnsSectionRefund,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    summaryRow(context, l10n.returnsAmountInclVat,
                        money(_totals.returned, currency: _currency),
                        strong: true),
                    summaryRow(
                        context,
                        _purchase
                            ? l10n.returnsDeductFromSupplierDebt
                            : l10n.returnsDeductFromOrderDebt,
                        money(_credit, currency: _currency),
                        color: p.primaryInk),
                    summaryRow(
                        context,
                        _purchase
                            ? l10n.returnsRemainingFromSupplier
                            : l10n.returnsRemainingRefundable,
                        money(_max, currency: _currency)),
                    const SizedBox(height: 6),
                    if (_totals.returned > 0 && _max <= 0)
                      infoBox(
                          context,
                          _purchase
                              ? l10n.returnsAllDeductedSupplier
                              : l10n.returnsAllDeductedOrder)
                    else if (_max > 0)
                      SettleSection(
                        state: _settle,
                        accounts: _accounts,
                        max: _max,
                        incoming: _purchase,
                        currency: _currency,
                        title:
                            _purchase ? l10n.returnsSupplierRefundToCash : null,
                        subtitle:
                            _purchase ? l10n.returnsSupplierRefundHint : null,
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
                Text(context.l10n.returnsReturnAmount,
                    style: context.type.caption),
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
                child: Text(context.l10n.commonCancelForm))),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('save-return'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(context.l10n.commonSave),
        ),
      ]),
    );
  }
}
