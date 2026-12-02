import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../orders/orders_module.dart';
import '../../products/products_module.dart';
import '../data/return_repository.dart';
import '../returns_module.dart';
import '../../../l10n/l10n.dart';

/// Barkod tara: okutulan urunu veritabaninda bulur ve ne yapilacagini sorar
/// (teslimat, iade, degisim, urun karti). Sayfa acilinca kamera hemen acilir;
/// kamerasiz cihazda barkod elle de girilebilir.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key, this.repository, this.autoScan = true});
  final ReturnRepository? repository;

  /// Acilista kamerayi otomatik ac (testte kapatilir).
  final bool autoScan;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  late final ReturnRepository _repo = widget.repository ?? ReturnRepository();
  final _codeC = TextEditingController();

  bool _searching = false;
  String? _code;
  Map<String, dynamic>? _product;

  /// Aktif urun yoksa ayni barkodlu pasif urun (yeni kayit yerine aktif edilir).
  Map<String, dynamic>? _inactive;
  double? _stock;
  String? _stockError;
  String? _error;

  /// Teslimat icin siparisler aranirken cift dokunmayi engeller.
  bool _delivering = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoScan) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
    }
  }

  @override
  void dispose() {
    _codeC.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.trim().isEmpty || !mounted) return;
    _codeC.text = productBarcodeOf(code);
    await _lookup(code);
  }

  Future<void> _lookup(String code) async {
    setState(() {
      _searching = true;
      _code = code.trim();
      _product = null;
      _inactive = null;
      _stock = null;
      _stockError = null;
      _error = null;
    });
    try {
      final p = await _repo.productByBarcode(code);
      final inactive =
          p == null ? await _repo.productByBarcode(code, active: false) : null;
      double? stock;
      String? stockError;
      if (p != null) {
        try {
          final rows = await _repo.productStocks('${p['id']}');
          stock = rows.fold<double>(
              0, (a, r) => a + ((r['quantity'] as num?)?.toDouble() ?? 0));
        } catch (e) {
          // Stok ek bilgi; urun yine gosterilir, stok satiri hatayi soyler.
          stockError = apiErrorMessage(e);
        }
      }
      if (!mounted) return;
      setState(() {
        _searching = false;
        _product = p;
        _inactive = inactive;
        _stock = stock;
        _stockError = stockError;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _searching = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  /// Bulunamayan barkodla yeni urun ac; kaydedilirse urun yeniden aranir ve
  /// aksiyonlar (teslimat, iade...) hemen gelir.
  Future<void> _addProduct() async {
    final code = _code;
    if (code == null) return;
    final id = await context.pushNewProductFromScan(code);
    if (id != null && mounted) await _lookup(code);
  }

  Future<void> _deliver() async {
    if (_delivering) return;
    final pid = '${_product!['id']}';
    setState(() => _delivering = true);
    try {
      final orders = await _repo.openDeliveryOrders(pid);
      final names = orders.isEmpty
          ? const <String, String>{}
          : await _repo.partnerNames();
      if (!mounted) return;
      if (orders.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.returnsScanNoPendingOrder)));
        return;
      }
      if (orders.length == 1) {
        return context.goOrderDetail('${orders.first['id']}');
      }
      final id = await showModalBottomSheet<String>(
        context: context,
        useRootNavigator: true,
        showDragHandle: true,
        backgroundColor: context.palette.surface,
        builder: (ctx) => SafeArea(
          child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(ctx.l10n.returnsScanPendingOrders,
                    style: context.type.title),
                const SizedBox(height: 10),
                for (final o in orders)
                  Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(names['${o['customer_id']}'] ??
                            ctx.l10n.returnsCustomer),
                        subtitle: Text(
                            '${o['code'] ?? ctx.l10n.returnsOrder} · ${dayText(o['order_date'])}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(ctx).pop('${o['id']}'),
                      )),
              ]),
        ),
      );
      if (id != null && mounted) context.goOrderDetail(id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _delivering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final prod = _product;
    final l10n = context.l10n;
    final children = <Widget>[
      HanioCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FilledButton.icon(
            key: const ValueKey('scan'),
            onPressed: _searching ? null : _scan,
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(_code == null
                ? l10n.returnsScanButton
                : l10n.returnsRescanButton),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('manual-code'),
                controller: _codeC,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                    hintText: l10n.returnsManualCodeHint, isDense: true),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) _lookup(v);
                },
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _searching
                  ? null
                  : () {
                      final v = _codeC.text.trim();
                      if (v.isNotEmpty) _lookup(v);
                    },
              child: Text(l10n.returnsSearchButton),
            ),
          ]),
        ]),
      ),
    ];

    if (_searching) {
      children.add(const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator())));
    } else if (_error != null) {
      children.add(
          HanioError(message: _error, onRetry: () => _lookup(_code ?? '')));
    } else if (_code != null && prod == null && _inactive != null) {
      children.add(HanioEmptyState(
        icon: Icons.visibility_off_outlined,
        title: l10n.returnsProductInactiveTitle,
        subtitle: l10n.returnsProductInactiveSubtitle(
            productBarcodeOf(_code!), '${_inactive!['name']}'),
        action: OutlinedButton.icon(
          key: const ValueKey('act-inactive-product'),
          onPressed: () => context.goProductDetail('${_inactive!['id']}'),
          icon: const Icon(Icons.info_outline),
          label: Text(l10n.returnsOpenProductCard),
        ),
      ));
    } else if (_code != null && prod == null) {
      children.add(HanioEmptyState(
        icon: Icons.search_off,
        title: l10n.returnsProductNotFound,
        subtitle: _notFoundText(_code!),
        action: FilledButton.icon(
          key: const ValueKey('act-add-product'),
          onPressed: _addProduct,
          icon: const Icon(Icons.add),
          label: Text(l10n.returnsAddProduct),
        ),
      ));
    } else if (prod != null) {
      final pid = '${prod['id']}';
      children.add(HanioCard(
        child: Row(children: [
          const HanioAvatar('', icon: Icons.inventory_2_outlined, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${prod['name']}', style: context.type.title),
              const SizedBox(height: 2),
              Text(
                [
                  if ((prod['sku'] ?? '').toString().isNotEmpty)
                    l10n.returnsSkuLabel('${prod['sku']}'),
                  if (_stock != null)
                    '${l10n.returnsStockLabel(qty(_stock))} ${prod['unit'] ?? ''}'
                        .trim(),
                  if (_stockError != null) l10n.returnsStockLoadError,
                  money(prod['price'], currency: '${prod['currency'] ?? ''}'),
                ].join(' · '),
                style: context.type.label
                    .copyWith(fontWeight: FontWeight.w400, color: p.ink3),
              ),
            ]),
          ),
          if ((prod['tracking'] ?? 'none') != 'none')
            HanioChip(
                prod['tracking'] == 'serial'
                    ? l10n.returnsSerialTracked
                    : l10n.returnsLotTracked,
                tone: HanioTone.neutral),
        ]),
      ));
      children.add(HanioSectionLabel(l10n.returnsScanWhatNext));
      children.addAll([
        _action(context, Icons.local_shipping_outlined, l10n.returnsActDeliver,
            l10n.returnsActDeliverSub, _deliver,
            key: 'act-deliver', busy: _delivering),
        _action(
            context,
            Icons.assignment_return_outlined,
            l10n.returnsActReturn,
            l10n.returnsActReturnSub,
            () => context.goNewReturn(productId: pid),
            key: 'act-return'),
        _action(
            context,
            Icons.north_east,
            l10n.returnsActPurchaseReturn,
            l10n.returnsActPurchaseReturnSub,
            () => context.goNewReturn(productId: pid, direction: 'purchase'),
            key: 'act-purchase-return'),
        _action(
            context,
            Icons.south_west,
            l10n.returnsActExchangeIn,
            l10n.returnsActExchangeInSub,
            () => context.goNewExchange(productId: pid, side: 'in'),
            key: 'act-exchange-in'),
        _action(
            context,
            Icons.north_east,
            l10n.returnsActExchangeOut,
            l10n.returnsActExchangeOutSub,
            () => context.goNewExchange(productId: pid, side: 'out'),
            key: 'act-exchange-out'),
        _action(context, Icons.info_outline, l10n.returnsActProduct,
            l10n.returnsActProductSub, () => context.goProductDetail(pid),
            key: 'act-product'),
      ]);
    } else {
      children.add(_hint(context));
    }
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: HanioBody(children: children)),
      ),
    );
  }

  /// Bulunamayan kodun ozeti: barkod ve GS1 kodundan okunan parti/seri/SKT.
  String _notFoundText(String code) {
    final g = parseGs1(code);
    final l10n = context.l10n;
    final read = [
      if (g?.lot != null) l10n.returnsGs1Lot('${g!.lot}'),
      if (g?.serial != null) l10n.returnsGs1Serial('${g!.serial}'),
      if (g?.expiry != null) l10n.returnsGs1Expiry(_date(g!.expiry!)),
    ];
    return [
      l10n.returnsBarcodeLine(productBarcodeOf(code)),
      if (read.isNotEmpty) read.join(' · '),
      l10n.returnsNoProductForBarcode,
    ].join('\n');
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  Widget _hint(BuildContext context) => Text(
        context.l10n.returnsScanHint,
        textAlign: TextAlign.center,
        style: context.type.bodySm.copyWith(color: context.palette.ink3),
      );

  Widget _action(BuildContext context, IconData icon, String title,
      String subtitle, VoidCallback onTap,
      {required String key, bool busy = false}) {
    final p = context.palette;
    return HanioListCard(
      key: ValueKey(key),
      onTap: busy ? null : onTap,
      leading: HanioAvatar('', icon: icon, size: 40),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(Icons.chevron_right, color: p.ink3),
    );
  }
}
