import 'package:flutter/material.dart';

import '../../logic/order_list_cubit.dart';

const _deliveryLabels = {
  'pending': 'Bekliyor',
  'partial': 'Kısmi',
  'delivered': 'Teslim'
};

Future<OrderFilter?> showOrderFilter(
  BuildContext context, {
  required OrderFilter current,
  required Map<String, String> customers,
}) {
  return showModalBottomSheet<OrderFilter>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _OrderFilterSheet(current: current, customers: customers),
  );
}

class _OrderFilterSheet extends StatefulWidget {
  const _OrderFilterSheet({required this.current, required this.customers});
  final OrderFilter current;
  final Map<String, String> customers;

  @override
  State<_OrderFilterSheet> createState() => _OrderFilterSheetState();
}

class _OrderFilterSheetState extends State<_OrderFilterSheet> {
  String? _customer;
  String _delivery = '';
  String? _from;
  String? _to;
  late final TextEditingController _min;
  late final TextEditingController _max;

  @override
  void initState() {
    super.initState();
    _customer = widget.current.customerId;
    _delivery = widget.current.deliveryStatus;
    _from = widget.current.dateFrom;
    _to = widget.current.dateTo;
    _min = TextEditingController(
        text: widget.current.minTotal?.toStringAsFixed(0) ?? '');
    _max = TextEditingController(
        text: widget.current.maxTotal?.toStringAsFixed(0) ?? '');
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  double? _d(String s) =>
      s.trim().isEmpty ? null : double.tryParse(s.trim().replaceAll(',', '.'));

  Future<void> _pick(bool from) async {
    final init =
        DateTime.tryParse((from ? _from : _to) ?? '') ?? DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: init,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d != null) {
      final s =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      setState(() => from ? _from = s : _to = s);
    }
  }

  Widget _dateBox(String label, String? value, VoidCallback onTap,
          VoidCallback onClear) =>
      InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: value == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: onClear),
          ),
          child: Text(value ?? 'Seçilmedi'),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 4,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Text('Filtrele', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(
                      context,
                      OrderFilter(
                          status: widget.current.status,
                          paymentStatus: widget.current.paymentStatus)),
                  child: const Text('Temizle'),
                ),
              ]),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _customer,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Müşteri', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Tümü')),
                  for (final e in widget.customers.entries)
                    DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value.isEmpty ? e.key : e.value)),
                ],
                onChanged: (v) => setState(() => _customer = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _delivery.isEmpty ? null : _delivery,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Teslim durumu', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Tümü')),
                  for (final e in _deliveryLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _delivery = v ?? ''),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: _dateBox('Başlangıç', _from, () => _pick(true),
                        () => setState(() => _from = null))),
                const SizedBox(width: 12),
                Expanded(
                    child: _dateBox('Bitiş', _to, () => _pick(false),
                        () => setState(() => _to = null))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: TextField(
                        controller: _min,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'Min tutar',
                            border: OutlineInputBorder()))),
                const SizedBox(width: 12),
                Expanded(
                    child: TextField(
                        controller: _max,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'Max tutar',
                            border: OutlineInputBorder()))),
              ]),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  OrderFilter(
                    status: widget.current.status,
                    paymentStatus: widget.current.paymentStatus,
                    deliveryStatus: _delivery,
                    customerId: _customer,
                    dateFrom: _from,
                    dateTo: _to,
                    minTotal: _d(_min.text),
                    maxTotal: _d(_max.text),
                  ),
                ),
                child: const Text('Uygula'),
              ),
            ]),
      ),
    );
  }
}
