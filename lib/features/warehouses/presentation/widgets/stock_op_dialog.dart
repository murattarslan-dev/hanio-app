import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/utils/format.dart';
import '../../data/warehouse_repository.dart';

/// Stok islemi: bu depoya giris/cikis ya da baska depoya transfer.
/// Basariliysa Navigator.pop(context, true).
class StockOpDialog extends StatefulWidget {
  const StockOpDialog(
      {super.key, required this.warehouseId, required this.names});

  final String warehouseId;
  final Map<String, String> names; // productId -> ad

  @override
  State<StockOpDialog> createState() => _StockOpDialogState();
}

class _StockOpDialogState extends State<StockOpDialog> {
  final _repo = WarehouseRepository();
  final _qty = TextEditingController();

  String _type = 'in';
  String? _productId;
  String? _target;
  List<Map<String, dynamic>> _warehouses = const [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadWarehouses();
  }

  Future<void> _loadWarehouses() async {
    try {
      // Transfer hedefi: yalniz aktif depolar.
      final all = await _repo.list(active: true, limit: 100);
      if (!mounted) return;
      setState(() => _warehouses = all.items
          .where((w) => w['id'].toString() != widget.warehouseId)
          .toList());
    } catch (_) {}
  }

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _submit() async {
    final pid = _productId;
    final quantity = double.tryParse(unformatInput(_qty.text)) ?? 0;
    if (pid == null) return _snack('Urun sec');
    if (quantity <= 0) return _snack('Gecerli miktar gir');

    Map<String, dynamic> body;
    if (_type == 'transfer') {
      if (_target == null) return _snack('Hedef depo sec');
      body = {
        'type': 'transfer',
        'product_id': pid,
        'from_warehouse_id': widget.warehouseId,
        'to_warehouse_id': _target,
        'quantity': quantity,
      };
    } else {
      body = {
        'type': _type,
        'product_id': pid,
        'warehouse_id': widget.warehouseId,
        'quantity': quantity
      };
    }

    setState(() => _submitting = true);
    try {
      await _repo.moveStock(body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Stok islemi'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'in', label: Text('Giris')),
                ButtonSegment(value: 'out', label: Text('Cikis')),
                ButtonSegment(value: 'transfer', label: Text('Transfer')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _productId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Urun'),
              items: [
                for (final e in widget.names.entries)
                  DropdownMenuItem(
                      value: e.key,
                      child: Text(e.value.isEmpty ? e.key : e.value)),
              ],
              onChanged: (v) => setState(() => _productId = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qty,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [ThousandsInputFormatter()],
              decoration: const InputDecoration(labelText: 'Miktar'),
            ),
            if (_type == 'transfer') ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _target,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Hedef depo'),
                items: [
                  for (final w in _warehouses)
                    DropdownMenuItem(
                        value: w['id'].toString(),
                        child: Text((w['name'] ?? '').toString())),
                ],
                onChanged: (v) => setState(() => _target = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context, false),
            child: const Text('Iptal')),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}
