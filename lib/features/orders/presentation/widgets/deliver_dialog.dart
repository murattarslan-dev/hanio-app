import 'package:flutter/material.dart';

import '../../../../core/utils/format.dart';

/// Teslimat sonucu: satirlar + teslimatin GERCEKTE oldugu tarih.
/// Tarih gecmise alinabilir; stok hareketi de siparisin teslim tarihi de
/// bu degeri alir (bkz. API deliverReq.delivered_at).
typedef DeliverResult = ({List<Map<String, dynamic>> lines, DateTime deliveredAt});

/// Siparis teslimi: teslim tarihi + her kalem icin miktar (+ urunlu ise depo).
/// Onaylaninca [DeliverResult] dondurur; iptalde null.
class DeliverDialog extends StatefulWidget {
  const DeliverDialog({super.key, required this.items, required this.warehouses});

  final List<Map<String, dynamic>> items;
  final Map<String, String> warehouses; // id -> ad

  @override
  State<DeliverDialog> createState() => _DeliverDialogState();
}

class _LineState {
  final Map<String, dynamic> item;
  final TextEditingController qtyC = TextEditingController();
  String? warehouseId;
  _LineState(this.item);

  double get ordered => (item['quantity'] is num) ? (item['quantity'] as num).toDouble() : 0;
  double get delivered =>
      (item['delivered_quantity'] is num) ? (item['delivered_quantity'] as num).toDouble() : 0;
  double get remaining => ordered - delivered;
  bool get hasProduct => (item['product_id'] ?? '').toString().isNotEmpty;
  double get qty => double.tryParse(unformatInput(qtyC.text)) ?? 0;

  void dispose() => qtyC.dispose();
}

class _DeliverDialogState extends State<DeliverDialog> {
  late final List<_LineState> _lines;

  /// Teslimatin gerceklestigi tarih. Varsayilan bugun; gecmise alinabilir.
  DateTime _deliveredAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    final firstWh = widget.warehouses.isNotEmpty ? widget.warehouses.keys.first : null;
    _lines = widget.items.map((it) {
      final l = _LineState(it);
      final rem = l.remaining;
      if (rem > 0) l.qtyC.text = numToInput(rem);
      if (l.hasProduct) l.warehouseId = firstWh;
      return l;
    }).toList();
  }

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final lines = <Map<String, dynamic>>[];
    for (final l in _lines) {
      if (l.qty <= 0) continue;
      if (l.hasProduct && l.warehouseId == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Urunlu kalem icin depo sec')));
        return;
      }
      lines.add({
        'order_item_id': l.item['id'],
        'quantity': l.qty,
        if (l.hasProduct) 'warehouse_id': l.warehouseId,
      });
    }
    if (lines.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Teslim edilecek miktar gir')));
      return;
    }
    Navigator.pop<DeliverResult>(context, (lines: lines, deliveredAt: _deliveredAt));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _deliveredAt,
      firstDate: DateTime(now.year - 5),
      lastDate: now, // ileri tarihli teslimat yok
      helpText: 'Teslim tarihi',
    );
    if (d != null) setState(() => _deliveredAt = d);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Teslim et'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.warehouses.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Once depo olusturmalisin.',
                    style: TextStyle(color: scheme.error)),
              ),
            _dateRow(scheme),
            for (final l in _lines) _lineCard(l, scheme),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Iptal')),
        FilledButton(onPressed: _submit, child: const Text('Teslim et')),
      ],
    );
  }

  /// Teslim tarihi secici. Bugunden farkliysa gecmise donuk oldugu belirtilir
  /// ki kullanici stok cikisinin o tarihe yazilacagini bilsin.
  Widget _dateRow(ColorScheme scheme) {
    final now = DateTime.now();
    final isToday = _deliveredAt.year == now.year &&
        _deliveredAt.month == now.month &&
        _deliveredAt.day == now.day;
    String two(int n) => n.toString().padLeft(2, '0');
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'Teslim tarihi',
            isDense: true,
            border: const OutlineInputBorder(),
            helperText: isToday ? null : 'Geçmişe dönük: stok bu tarihe işlenir',
          ),
          child: Row(children: [
            Expanded(
              child: Text(
                  '${two(_deliveredAt.day)}.${two(_deliveredAt.month)}.${_deliveredAt.year}'),
            ),
            Icon(Icons.calendar_month_outlined, size: 18, color: scheme.outline),
          ]),
        ),
      ),
    );
  }

  Widget _lineCard(_LineState l, ColorScheme scheme) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Paket bileseni ise paket adi (detay sayfasi '_group_name' ekler).
          if ((l.item['_group_name'] ?? '').toString().isNotEmpty)
            Text('Paket: ${l.item['_group_name']}',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: scheme.tertiary)),
          Text((l.item['name_snapshot'] ?? 'Urun').toString(),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('Sipariş: ${qty(l.ordered)}  ·  Teslim: ${qty(l.delivered)}  ·  Kalan: ${qty(l.remaining)}',
              style: TextStyle(fontSize: 12, color: scheme.outline)),
          const SizedBox(height: 8),
          Row(children: [
            SizedBox(
              width: 110,
              child: TextField(
                controller: l.qtyC,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [ThousandsInputFormatter()],
                decoration: const InputDecoration(labelText: 'Miktar', isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            if (l.hasProduct)
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: l.warehouseId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Depo', isDense: true),
                  items: [
                    for (final e in widget.warehouses.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value.isEmpty ? e.key : e.value)),
                  ],
                  onChanged: (v) => setState(() => l.warehouseId = v),
                ),
              )
            else
              Expanded(child: Text('Serbest kalem (stok yok)', style: TextStyle(color: scheme.outline))),
          ]),
        ]),
      ),
    );
  }
}
