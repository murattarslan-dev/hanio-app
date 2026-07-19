import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../data/order_repository.dart';

class OrderFormPage extends StatefulWidget {
  const OrderFormPage({super.key});

  @override
  State<OrderFormPage> createState() => _OrderFormPageState();
}

class _ItemRow {
  String? productId;
  final name = TextEditingController();
  final qtyC = TextEditingController(text: '1');
  final priceC = TextEditingController();
  final discountC = TextEditingController();
  final taxC = TextEditingController();

  double get qty => double.tryParse(unformatInput(qtyC.text)) ?? 0;
  double get price => double.tryParse(unformatInput(priceC.text)) ?? 0;
  double get discount => double.tryParse(unformatInput(discountC.text)) ?? 0;
  double get tax => double.tryParse(unformatInput(taxC.text)) ?? 0;
  double get base => qty * price - discount;
  double get taxAmount => base * tax / 100;

  void dispose() {
    name.dispose();
    qtyC.dispose();
    priceC.dispose();
    discountC.dispose();
    taxC.dispose();
  }
}

class _InstRow {
  DateTime dueDate;
  final amountC = TextEditingController();
  _InstRow(this.dueDate);
  double get amount => double.tryParse(unformatInput(amountC.text)) ?? 0;
  void dispose() => amountC.dispose();
}

class _OrderFormPageState extends State<OrderFormPage> {
  final _repo = OrderRepository();

  Map<String, String> _partners = {};
  List<Map<String, dynamic>> _products = const [];
  bool _loading = true;

  String? _customerId;
  String _direction = 'sale'; // sale | purchase
  DateTime _orderDate = DateTime.now();
  String _currency = 'TRY';
  final _fxC = TextEditingController();
  Map<String, double> _rates = const {};
  String _status = 'confirmed';
  final _notes = TextEditingController();
  final List<_ItemRow> _items = [_ItemRow()];
  final List<_InstRow> _insts = [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await _repo.partnerNames();
      final pr = await _repo.products();
      Map<String, double> rates = const {};
      try {
        rates = await _repo.latestRates();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _partners = p;
        _products = pr;
        _rates = rates;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
  }

  double get _fxRate {
    if (_currency == 'TRY') return 1;
    return double.tryParse(unformatInput(_fxC.text)) ?? 0;
  }

  void _onCurrency(String? v) {
    setState(() {
      _currency = v ?? 'TRY';
      if (_currency == 'TRY') {
        _fxC.text = '';
      } else {
        final r = _rates[_currency] ?? 0;
        if (r > 0) _fxC.text = numToInput(double.parse(r.toStringAsFixed(4)));
      }
    });
  }

  @override
  void dispose() {
    _notes.dispose();
    _fxC.dispose();
    for (final it in _items) {
      it.dispose();
    }
    for (final i in _insts) {
      i.dispose();
    }
    super.dispose();
  }

  double get _subtotal => _items.fold(0, (s, it) => s + it.base);
  double get _taxTotal => _items.fold(0, (s, it) => s + it.taxAmount);
  double get _grand => _subtotal + _taxTotal;

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _pickProduct(_ItemRow row, String? id) {
    row.productId = id;
    final p = _products.firstWhere((e) => e['id'].toString() == id, orElse: () => {});
    if (p.isNotEmpty) {
      row.name.text = (p['name'] ?? '').toString();
      row.priceC.text = numToInput(p['price']);
      row.taxC.text = numToInput(p['tax_rate']);
    }
    setState(() {});
  }

  Future<void> _pickOrderDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _orderDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _orderDate = d);
  }

  String _iso(DateTime d) => '${d.toIso8601String().split('T').first}T00:00:00Z';

  void _singleInstallment() {
    for (final i in _insts) {
      i.dispose();
    }
    _insts.clear();
    final row = _InstRow(_orderDate)..amountC.text = numToInput(_grand);
    setState(() => _insts.add(row));
  }

  Future<void> _splitMonthly() async {
    final ctrl = TextEditingController(text: '3');
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aylik taksit'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Taksit sayisi'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgec')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim()) ?? 0),
              child: const Text('Olustur')),
        ],
      ),
    );
    if (n == null || n < 1) return;
    for (final i in _insts) {
      i.dispose();
    }
    _insts.clear();
    final per = (_grand / n);
    // yuvarlama farkini son taksite ekle
    final perR = double.parse(per.toStringAsFixed(2));
    for (var k = 0; k < n; k++) {
      final due = DateTime(_orderDate.year, _orderDate.month + k + 1, _orderDate.day);
      final amount = k == n - 1 ? double.parse((_grand - perR * (n - 1)).toStringAsFixed(2)) : perR;
      _insts.add(_InstRow(due)..amountC.text = numToInput(amount));
    }
    setState(() {});
  }

  Future<void> _pickInstDate(_InstRow row) async {
    final d = await showDatePicker(
      context: context,
      initialDate: row.dueDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => row.dueDate = d);
  }

  Future<void> _submit() async {
    if (_customerId == null) return _snack('Partner seç');
    final validItems = _items.where((it) => it.qty > 0 && it.productId != null).toList();
    if (validItems.isEmpty) return _snack('En az bir ürün seç');
    if (_currency != 'TRY' && _fxRate <= 0) return _snack('Kur girin');

    // Taksit tutari kontrolu (varsa)
    if (_insts.isNotEmpty) {
      final sum = _insts.fold<double>(0, (s, i) => s + i.amount);
      if ((sum - _grand).abs() > 0.05) {
        return _snack('Taksit toplami (${money(sum)}) genel toplamla (${money(_grand)}) esit degil');
      }
    }

    final body = <String, dynamic>{
      'customer_id': _customerId,
      'direction': _direction,
      'currency': _currency,
      if (_currency != 'TRY') 'fx_rate_to_try': _fxRate,
      'order_date': _iso(_orderDate),
      'status': _status,
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      'items': [
        for (final it in validItems)
          {
            'product_id': it.productId,
            'name_snapshot': it.name.text.trim(),
            'quantity': it.qty,
            'unit_price': it.price,
            'discount': it.discount,
            'tax_rate': it.tax,
          },
      ],
      if (_insts.isNotEmpty)
        'installments': [
          for (var i = 0; i < _insts.length; i++)
            {'seq': i + 1, 'due_date': _iso(_insts[i].dueDate), 'amount': _insts[i].amount},
        ],
    };

    setState(() => _submitting = true);
    try {
      await _repo.create(body);
      if (mounted) context.go('/m/orders');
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
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : Scaffold(
              appBar: AppBar(
                  title: const Text('Yeni sipariş'),
                  leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.go('/m/orders'))),
              body: const Center(child: CircularProgressIndicator()),
            );
    }
    final content = Column(children: [
      Expanded(child: _formList(context)),
      _footer(context),
    ]);
    if (isWide(context)) {
      return Column(children: [_webHeader(context), Expanded(child: content)]);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_direction == 'purchase' ? 'Yeni alış siparişi' : 'Yeni satış siparişi'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.go('/m/orders')),
      ),
      body: content,
    );
  }

  Widget _webHeader(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(children: [
        Text(_direction == 'purchase' ? 'Yeni alış siparişi' : 'Yeni satış siparişi', style: Theme.of(context).textTheme.titleLarge),
        const Spacer(),
        IconButton(icon: const Icon(Icons.close), onPressed: () => context.go('/m/orders')),
      ]),
    );
  }

  Widget _footer(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Genel toplam',
                    style: TextStyle(color: scheme.outline, fontSize: 12)),
                Text(money(_grand, currency: _currency),
                    style: Theme.of(context).textTheme.titleLarge),
              ]),
            ),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Kaydet'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _formList(BuildContext context) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Satis / Alis
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'sale', label: Text('Satış'), icon: Icon(Icons.sell_outlined, size: 18)),
                    ButtonSegment(value: 'purchase', label: Text('Alış'), icon: Icon(Icons.shopping_cart_outlined, size: 18)),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (s) => setState(() => _direction = s.first),
                ),
                const SizedBox(height: 14),
                // Partner
                DropdownButtonFormField<String>(
                  value: _customerId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: _direction == 'purchase' ? 'Tedarikçi' : 'Müşteri'),
                  items: [
                    for (final e in _partners.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value.isEmpty ? e.key : e.value)),
                  ],
                  onChanged: (v) => setState(() => _customerId = v),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: InkWell(
                      onTap: _pickOrderDate,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                            labelText: 'Tarih', suffixIcon: Icon(Icons.calendar_today_outlined, size: 18)),
                        child: Text(_orderDate.toIso8601String().split('T').first),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _currency,
                      decoration: const InputDecoration(labelText: 'Döviz'),
                      items: const [
                        DropdownMenuItem(value: 'TRY', child: Text('TRY')),
                        DropdownMenuItem(value: 'USD', child: Text('USD')),
                        DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                      ],
                      onChanged: _onCurrency,
                    ),
                  ),
                ]),
                if (_currency != 'TRY') ...[
                  const SizedBox(height: 12),
                  _numField(_fxC, 'Kur (1 $_currency = ? TRY)'),
                  if (_fxRate > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('TRY karşılığı: ${money(_grand * _fxRate)}',
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
                    ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _status,
                  decoration: const InputDecoration(labelText: 'Durum'),
                  items: const [
                    DropdownMenuItem(value: 'draft', child: Text('Taslak')),
                    DropdownMenuItem(value: 'confirmed', child: Text('Onaylandı')),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? 'confirmed'),
                ),
                const SizedBox(height: 20),

                // Urunler
                Row(children: [
                  Expanded(child: Text('Ürünler', style: Theme.of(context).textTheme.titleSmall)),
                  TextButton.icon(
                    onPressed: () => setState(() => _items.add(_ItemRow())),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Ürün ekle'),
                  ),
                ]),
                for (final row in _items) _itemCard(row),
                const SizedBox(height: 8),

                // Toplamlar
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      _totRow('Ara toplam', _subtotal),
                      _totRow('KDV', _taxTotal),
                      _totRow('Genel toplam', _grand, bold: true),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),

                // Taksitler
                Row(children: [
                  Expanded(child: Text('Taksitler', style: Theme.of(context).textTheme.titleSmall)),
                  TextButton(onPressed: _singleInstallment, child: const Text('Tek cekim')),
                  TextButton(onPressed: _splitMonthly, child: const Text('Aylik bol')),
                ]),
                if (_insts.isEmpty)
                  Text('Bos birakilirsa tek taksit olusturulur.',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12)),
                for (var i = 0; i < _insts.length; i++) _instCard(i),
                if (_insts.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _insts.add(_InstRow(_orderDate))),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Taksit ekle'),
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Not'),
                ),
                const SizedBox(height: 24),
              ],
            );

  Widget _totRow(String label, double value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: TextStyle(color: bold ? null : Theme.of(context).colorScheme.outline)),
          Text(money(value, currency: _currency),
              style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
        ]),
      );

  Widget _itemCard(_ItemRow row) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: row.productId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Ürün', isDense: true),
                items: [
                  for (final p in _products)
                    DropdownMenuItem(value: p['id'].toString(), child: Text((p['name'] ?? '').toString())),
                ],
                onChanged: (v) => _pickProduct(row, v),
              ),
            ),
            if (_items.length > 1)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: () => setState(() {
                  _items.remove(row);
                  row.dispose();
                }),
              ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _numField(row.qtyC, 'Miktar')),
            const SizedBox(width: 8),
            Expanded(child: _numField(row.priceC, 'Birim fiyat')),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _numField(row.discountC, 'Iskonto')),
            const SizedBox(width: 8),
            Expanded(child: _numField(row.taxC, 'KDV %')),
          ]),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text('Satir: ${money(row.base + row.taxAmount, currency: _currency)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }

  Widget _numField(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        decoration: InputDecoration(labelText: label, isDense: true),
        onChanged: (_) => setState(() {}),
      );

  Widget _instCard(int i) {
    final row = _insts[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        CircleAvatar(radius: 14, child: Text('${i + 1}')),
        const SizedBox(width: 10),
        Expanded(
          child: InkWell(
            onTap: () => _pickInstDate(row),
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Vade', isDense: true),
              child: Text(row.dueDate.toIso8601String().split('T').first),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: _numField(row.amountC, 'Tutar')),
        IconButton(
          icon: const Icon(Icons.delete_outline, size: 20),
          onPressed: () => setState(() {
            _insts.removeAt(i);
            row.dispose();
          }),
        ),
      ]),
    );
  }
}
