import 'package:flutter/material.dart';

import '../../../../core/utils/form_values.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../core/widgets/partner_picker.dart';
import '../../logic/order_list_cubit.dart';

const _deliveryLabels = {
  'pending': 'Bekliyor',
  'partial': 'Kısmi',
  'delivered': 'Teslim'
};

/// Gelismis filtre paneli. Musteri sunucuda aranarak secilir
/// ([search], `PartnerPickerField`); [customerName] secili musterinin
/// gosterilecek adi. Durum/odeme cipleri ve arama kutusu [current]'tan korunur.
Future<OrderFilter?> showOrderFilter(
  BuildContext context, {
  required OrderFilter current,
  required PartnerSearch search,
  String? customerName,
}) {
  return showModalBottomSheet<OrderFilter>(
    context: context,
    // Kok navigator: kabugun yuzen hub'inin USTUNDE acilsin (Uygula gorunsun).
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _OrderFilterSheet(
        current: current, search: search, customerName: customerName),
  );
}

class _OrderFilterSheet extends StatefulWidget {
  const _OrderFilterSheet(
      {required this.current, required this.search, this.customerName});
  final OrderFilter current;
  final PartnerSearch search;
  final String? customerName;

  @override
  State<_OrderFilterSheet> createState() => _OrderFilterSheetState();
}

class _OrderFilterSheetState extends State<_OrderFilterSheet> {
  String? _customer;
  String? _customerName;
  String _delivery = '';
  String? _from;
  String? _to;
  late final TextEditingController _min;
  late final TextEditingController _max;

  @override
  void initState() {
    super.initState();
    _customer = widget.current.customerId;
    _customerName = widget.current.customerName ?? widget.customerName;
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

  double? _d(String s) => parseNum(s);

  /// Tarih araligi ters mi (ISO yyyy-mm-dd metinleri sirali karsilastirilir).
  String? get _dateErr =>
      _from != null && _to != null && _from!.compareTo(_to!) > 0
          ? 'Bitiş, başlangıçtan önce olamaz'
          : null;

  String? get _amountErr => rangeText(_min.text, _max.text);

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

  Widget _dateBox(
          String label, String? value, VoidCallback onTap, VoidCallback onClear,
          {String? error}) =>
      InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            errorMaxLines: 2,
            border: const OutlineInputBorder(),
            suffixIcon: value == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(
                    tooltip: '$label tarihini kaldır',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: onClear),
          ),
          child: Text(value == null ? 'Seçilmedi' : dayText(value)),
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
                          paymentStatus: widget.current.paymentStatus,
                          query: widget.current.query)),
                  child: const Text('Temizle'),
                ),
              ]),
              const SizedBox(height: 8),
              // Musteri: sunucuda aranir (ilk 100 kayitla sinirli degil).
              HanioField(
                label: 'Müşteri',
                child: Row(children: [
                  Expanded(
                    child: PartnerPickerField(
                      key: const ValueKey('filter-customer'),
                      name: _customer == null
                          ? null
                          : (_customerName?.isNotEmpty == true
                              ? _customerName
                              : 'Seçili müşteri'),
                      hint: 'Tümü',
                      search: widget.search,
                      onPicked: (m) => setState(() {
                        _customer = '${m['id']}';
                        _customerName = '${m['name'] ?? ''}';
                      }),
                    ),
                  ),
                  if (_customer != null)
                    IconButton(
                        tooltip: 'Müşteriyi kaldır',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                              _customer = null;
                              _customerName = null;
                            })),
                ]),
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
                        () => setState(() => _to = null),
                        error: _dateErr)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: TextField(
                        controller: _min,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'En az tutar',
                            border: OutlineInputBorder()))),
                const SizedBox(width: 12),
                Expanded(
                    child: TextField(
                        controller: _max,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                            labelText: 'En çok tutar',
                            errorText: _amountErr,
                            errorMaxLines: 2,
                            border: const OutlineInputBorder()))),
              ]),
              const SizedBox(height: 16),
              FilledButton(
                // Ters aralik uygulanmaz (sonuc hep bos olurdu).
                onPressed: _dateErr != null || _amountErr != null
                    ? null
                    : () => Navigator.pop(
                          context,
                          OrderFilter(
                            status: widget.current.status,
                            paymentStatus: widget.current.paymentStatus,
                            query: widget.current.query,
                            deliveryStatus: _delivery,
                            customerId: _customer,
                            customerName:
                                _customer == null ? null : _customerName,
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
