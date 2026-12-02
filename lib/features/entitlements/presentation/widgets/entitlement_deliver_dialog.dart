import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/expired_lot_confirm.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/entitlement_repository.dart';
import 'serial_entry.dart';
import '../../../../l10n/l10n.dart';

/// Musterinin bir hakkindan teslimat. Kategori hakkinda verilecek urun
/// (ör. Abutment 3102) burada secilir; seri/lot takipli urunde numaralar
/// girilir. Miktar sunucuda en eski siparisten baslayarak dusulur.
/// Basarili teslimatta true doner.
Future<bool?> showEntitlementDeliverDialog(
  BuildContext context, {
  required String customerId,
  required Map<String, dynamic> entitlement,
}) =>
    showDialog<bool>(
      context: context,
      // Disari dokununca girilen bilgi kaybolmasin; Vazgec onay sorar.
      barrierDismissible: false,
      builder: (_) =>
          _EntitlementDeliverDialog(customerId: customerId, ent: entitlement),
    );

class _EntitlementDeliverDialog extends StatefulWidget {
  const _EntitlementDeliverDialog(
      {required this.customerId, required this.ent});
  final String customerId;
  final Map<String, dynamic> ent;

  @override
  State<_EntitlementDeliverDialog> createState() =>
      _EntitlementDeliverDialogState();
}

class _EntitlementDeliverDialogState extends State<_EntitlementDeliverDialog> {
  final _repo = EntitlementRepository();
  final _qtyC = TextEditingController(text: '1');
  final _noteC = TextEditingController();
  final _serial = SerialEntryController();

  Map<String, String> _warehouses = const {};
  List<Map<String, dynamic>> _contacts = const [];
  List<Map<String, dynamic>> _products = const [];
  String? _warehouseId, _contactId, _productId;
  DateTime _at = DateTime.now();
  bool _loading = true, _saving = false, _dirty = false;
  String? _error;
  String? _loadError; // secenekler (depo, kisi, urun) yuklenemedi

  bool get _isCategory => widget.ent['kind'] == 'category';
  double get _remaining => parseNum(widget.ent['remaining']) ?? 0;
  double get _qty => parseNum(unformatInput(_qtyC.text)) ?? 0;

  Map<String, dynamic>? get _product {
    if (!_isCategory) {
      final p = widget.ent['product'];
      return p is Map ? Map<String, dynamic>.from(p) : null;
    }
    for (final p in _products) {
      if ('${p['id']}' == _productId) return p;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        _repo.warehouses(),
        _repo.contacts(widget.customerId),
        if (_isCategory) _repo.categoryProducts('${widget.ent['category']}'),
      ]);
      if (!mounted) return;
      setState(() {
        _warehouses = results[0] as Map<String, String>;
        _contacts = results[1] as List<Map<String, dynamic>>;
        if (_isCategory) _products = results[2] as List<Map<String, dynamic>>;
        // Depo bilerek secilir; tek depo varsa o secili gelir (gorunur).
        _warehouseId = _warehouses.length == 1 ? _warehouses.keys.first : null;
        if (_contacts.length == 1) _contactId = '${_contacts.first['id']}';
        if (!_isCategory) {
          _serial.reset('${_product?['tracking'] ?? 'none'}', _qty,
              barcode: _product?['barcode']);
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _cancel() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _qtyC.dispose();
    _noteC.dispose();
    _serial.dispose();
    super.dispose();
  }

  void _pickProduct(String? id) => setState(() {
        _dirty = true;
        _productId = id;
        _serial.reset('${_product?['tracking'] ?? 'none'}', _qty,
            barcode: _product?['barcode']);
      });

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: context.l10n.entitlementsDeliverDateHelp,
    );
    if (d != null) {
      setState(() {
        _at = d;
        _dirty = true;
      });
    }
  }

  Future<void> _submit() async {
    final q = _qty;
    final l10n = context.l10n;
    String? err;
    if (q <= 0) {
      err = l10n.entitlementsEnterQty;
    } else if (q > _remaining + 0.00005) {
      err = l10n.entitlementsQtyOverRemaining(qty(_remaining));
    } else if (_isCategory && _productId == null) {
      err = l10n.entitlementsPickProduct;
    } else if (_warehouseId == null) {
      err = l10n.entitlementsPickWarehouse;
    } else {
      err = _serial.validate(q);
    }
    if (err != null) return setState(() => _error = err);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final done = await runWithExpiredConfirm(
          context,
          (allow) => _repo.deliver({
                'customer_id': widget.customerId,
                'key': widget.ent['key'],
                if (_isCategory) 'product_id': _productId,
                'warehouse_id': _warehouseId,
                'quantity': q,
                if (_serial.active) 'serials': _serial.toJson(),
                if (_contactId != null) 'contact_id': _contactId,
                'delivered_at': _at.toIso8601String(),
                if (_noteC.text.trim().isNotEmpty) 'note': _noteC.text.trim(),
                if (allow) 'allow_expired': true,
              }));
      if (!mounted) return;
      if (done == null) return setState(() => _saving = false);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final unit = (widget.ent['unit'] ?? '').toString();
    final l10n = context.l10n;
    // Geri tusu da kaydedilmemis bilgiyi sormadan atmasin.
    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _cancel();
      },
      child: AlertDialog(
        title: Text(l10n.entitlementsDeliverTitle,
            style: TextStyle(fontWeight: FontWeight.w800, color: p.onSurface)),
        content: SizedBox(
          width: 440,
          child: _loading
              ? const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()))
              : _loadError != null
                  // Secenekler gelmeden form acilmaz (bos depo listesi degil).
                  ? SizedBox(
                      height: 180,
                      child: HanioError(
                          message:
                              l10n.entitlementsDeliverLoadError('$_loadError'),
                          onRetry: _load))
                  : SingleChildScrollView(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${widget.ent['name']}',
                                style: context.type.title),
                            Text(
                                l10n
                                    .entitlementsRemainingRight(
                                        qty(_remaining), unit)
                                    .trim(),
                                style: context.type.label
                                    .copyWith(color: p.primaryInk)),
                            const SizedBox(height: 12),
                            if (_isCategory)
                              DropdownButtonFormField<String>(
                                initialValue: _productId,
                                isExpanded: true,
                                decoration: InputDecoration(
                                    labelText: l10n.entitlementsProductToGive,
                                    isDense: true),
                                items: [
                                  for (final pr in _products)
                                    DropdownMenuItem(
                                      value: '${pr['id']}',
                                      child: Text(
                                        [
                                          pr['name'],
                                          if ((pr['sku'] ?? '')
                                              .toString()
                                              .isNotEmpty)
                                            pr['sku']
                                        ].join(' · '),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: _pickProduct,
                              ),
                            if (_isCategory && _products.isEmpty)
                              Text(l10n.entitlementsNoActiveProduct,
                                  style: context.type.caption
                                      .copyWith(color: p.danger)),
                            const SizedBox(height: 10),
                            Row(children: [
                              SizedBox(
                                width: 110,
                                child: TextField(
                                  controller: _qtyC,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  inputFormatters: [ThousandsInputFormatter()],
                                  onChanged: (_) =>
                                      setState(() => _dirty = true),
                                  decoration: InputDecoration(
                                      labelText: l10n.entitlementsQty,
                                      isDense: true,
                                      suffixText: unit),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _warehouseId,
                                  isExpanded: true,
                                  hint: Text(_warehouses.isEmpty
                                      ? l10n.entitlementsNoActiveWarehouse
                                      : l10n.entitlementsPickWarehouseHint),
                                  decoration: InputDecoration(
                                      labelText: l10n.entitlementsWarehouse,
                                      isDense: true),
                                  items: [
                                    for (final e in _warehouses.entries)
                                      DropdownMenuItem(
                                          value: e.key,
                                          child: Text(e.value,
                                              overflow: TextOverflow.ellipsis)),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _warehouseId = v;
                                    _dirty = true;
                                  }),
                                ),
                              ),
                            ]),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String?>(
                              initialValue: _contactId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                  labelText: l10n.entitlementsReceiver,
                                  isDense: true),
                              items: [
                                DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text(l10n.entitlementsNotSpecified)),
                                for (final ct in _contacts)
                                  DropdownMenuItem<String?>(
                                    value: '${ct['id']}',
                                    child: Text(
                                      [
                                        ct['name'],
                                        if ((ct['title'] ?? '')
                                            .toString()
                                            .isNotEmpty)
                                          ct['title']
                                      ].join(' · '),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() {
                                _contactId = v;
                                _dirty = true;
                              }),
                            ),
                            const SizedBox(height: 10),
                            InkWell(
                              borderRadius: BorderRadius.circular(4),
                              onTap: _pickDate,
                              child: InputDecorator(
                                decoration: InputDecoration(
                                    labelText: l10n.entitlementsDeliverDateHelp,
                                    isDense: true),
                                child: Text(dayText(_at)),
                              ),
                            ),
                            if (_product != null) ...[
                              const SizedBox(height: 4),
                              SerialEntry(controller: _serial, quantity: _qty),
                            ],
                            const SizedBox(height: 10),
                            TextField(
                              controller: _noteC,
                              onChanged: (_) => _dirty = true,
                              decoration: InputDecoration(
                                  labelText: l10n.entitlementsNoteOptional,
                                  isDense: true),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 10),
                              Text(_error!,
                                  style: TextStyle(
                                      color: p.danger,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ]),
                    ),
        ),
        actions: [
          TextButton(
              onPressed: _saving ? null : _cancel,
              child: Text(l10n.commonCancelForm)),
          FilledButton(
            onPressed:
                _loading || _saving || _loadError != null ? null : _submit,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.entitlementsDeliverButton),
          ),
        ],
      ),
    );
  }
}
