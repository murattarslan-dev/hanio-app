import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/stock_repository.dart';
import '../../logic/stock_lots.dart';
import 'expiry_chip.dart';

/// Bir urunun depodaki partileri (FEFO sirasiyla: SKT'si en yakin once),
/// lotsuz bakiyesi ve stoktaki seri numaralari.
Future<void> showLotsSheet(BuildContext context,
    {required String warehouseId,
    required String productId,
    required String productName,
    String unit = ''}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
      heightFactor: .7,
      child: _LotsSheet(
          warehouseId: warehouseId,
          productId: productId,
          productName: productName,
          unit: unit),
    ),
  );
}

class _LotsSheet extends StatefulWidget {
  const _LotsSheet(
      {required this.warehouseId,
      required this.productId,
      required this.productName,
      required this.unit});
  final String warehouseId, productId, productName, unit;

  @override
  State<_LotsSheet> createState() => _LotsSheetState();
}

class _LotsSheetState extends State<_LotsSheet> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _data = null;
    });
    try {
      final d = await StockRepository()
          .lots(warehouseId: widget.warehouseId, productId: widget.productId);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = _data;
    Widget body;
    if (_error != null) {
      body = HanioError(message: _error, onRetry: _load);
    } else if (d == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final lots = [
        for (final e in (d['lots'] as List? ?? const []))
          Map<String, dynamic>.from(e as Map)
      ];
      final serials = [
        for (final e in (d['serials'] as List? ?? const []))
          Map<String, dynamic>.from(e as Map)
      ];
      final lotless = (d['lotless'] as num?)?.toDouble() ?? 0;
      body = ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            Text('Çıkışta önce SKT\'si en yakın parti kullanılır (FEFO).',
                style: TextStyle(fontSize: 12.5, color: p.ink3)),
            const SizedBox(height: 10),
            for (var i = 0; i < lots.length; i++)
              _tile(
                p,
                leading: '${i + 1}',
                title: 'Lot ${lots[i]['lot_no']}',
                sub:
                    'Giriş ${dayLabel(parseDay(lots[i]['first_received_at']))}',
                qtyText: qty(lots[i]['quantity']),
                expiry: parseDay(lots[i]['expiry_date']),
              ),
            if (lotless != 0)
              _tile(p,
                  leading: '–',
                  title: 'Lotsuz bakiye',
                  sub: 'Parti girilmeden alınmış stok',
                  qtyText: qty(lotless)),
            if (serials.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('STOKTAKİ SERİLER · ${serials.length}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .5,
                      color: p.ink3)),
              const SizedBox(height: 6),
              for (final s in serials)
                _tile(p,
                    leading: '#',
                    title: '${s['serial_no']}',
                    sub: '${s['lot_no'] ?? ''}'.isEmpty
                        ? ''
                        : 'Lot ${s['lot_no']}',
                    qtyText: '1',
                    expiry: parseDay(s['expiry_date'])),
            ],
            if (lots.isEmpty && serials.isEmpty && lotless == 0)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Bu depoda stok yok',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.ink3)),
              ),
          ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
        child: Text(widget.productName,
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: p.onSurface)),
      ),
      Expanded(child: body),
    ]);
  }

  Widget _tile(AppPalette p,
      {required String leading,
      required String title,
      required String sub,
      required String qtyText,
      DateTime? expiry}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line)),
      child: Row(children: [
        CircleAvatar(
            radius: 14,
            backgroundColor: p.primaryTint,
            child: Text(leading,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: p.primaryInk))),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
            if (sub.isNotEmpty)
              Text(sub, style: TextStyle(fontSize: 12, color: p.ink3)),
            if (expiry != null) ...[
              const SizedBox(height: 4),
              ExpiryChip(expiry),
            ],
          ]),
        ),
        Text('$qtyText ${widget.unit}',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
    );
  }
}
