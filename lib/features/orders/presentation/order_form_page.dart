import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../data/order_repository.dart';
import '../orders_module.dart';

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
      if (mounted) context.goOrders();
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
          : const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
    }
    if (isWide(context)) {
      final content = Column(children: [
        Expanded(child: _formList(context)),
        _footer(context),
      ]);
      return Column(children: [_webHeader(context), Expanded(child: content)]);
    }
    return Scaffold(
      body: _formList(context),
    );
  }

  Widget _webHeader(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(children: [
        Text(_direction == 'purchase' ? 'Yeni alış siparişi' : 'Yeni satış siparişi',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.onSurface)),
        const Spacer(),
        IconButton(
            icon: Icon(Icons.close, color: p.ink2), onPressed: () => context.goOrders()),
      ]),
    );
  }

  Widget _footer(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Genel toplam', style: TextStyle(color: p.ink3, fontSize: 12)),
                Text(money(_grand, currency: _currency),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.onSurface)),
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

  // ---------- reskin helpers ----------

  Widget _sectionLabel(String t) {
    final p = context.palette;
    return Text(t.toUpperCase(),
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: p.ink3));
  }

  Widget _fieldLabel(String t) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(t,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.ink2)),
    );
  }

  Widget _labeled(String label, Widget field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_fieldLabel(label), field],
      );

  Widget _dirButton(
      {required IconData icon, required String label, required String value}) {
    final p = context.palette;
    final sel = _direction == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _direction = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: sel ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: sel ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: sel ? Colors.white : p.ink2),
            const SizedBox(width: 7),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: sel ? Colors.white : p.ink2)),
          ]),
        ),
      ),
    );
  }

  Widget _curButton(String c) {
    final p = context.palette;
    final sel = _currency == c;
    return GestureDetector(
      onTap: () => _onCurrency(c),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: sel ? p.primary : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: sel ? p.primary : p.line2),
        ),
        child: Text(c,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: sel ? Colors.white : p.ink2)),
      ),
    );
  }

  Widget _payButton(
      {required IconData icon, required String label, required bool sel, required VoidCallback onTap}) {
    final p = context.palette;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: sel ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: sel ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: sel ? Colors.white : p.ink2),
            const SizedBox(width: 7),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: sel ? Colors.white : p.ink2)),
          ]),
        ),
      ),
    );
  }

  Widget _formList(BuildContext context) {
    final p = context.palette;
    final hasInsts = _insts.isNotEmpty;
    final tekSel = _insts.length <= 1 && hasInsts;
    final vadeliSel = _insts.length > 1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
      children: [
        // Satis / Alis
        Row(children: [
          _dirButton(icon: Icons.trending_up, label: 'Satış', value: 'sale'),
          const SizedBox(width: 8),
          _dirButton(icon: Icons.trending_down, label: 'Alış', value: 'purchase'),
        ]),
        const SizedBox(height: 14),

        // Partner
        _labeled(
          _direction == 'purchase' ? 'Tedarikçi' : 'Müşteri',
          DropdownButtonFormField<String>(
            value: _customerId,
            isExpanded: true,
            decoration: const InputDecoration(hintText: 'Seçin…'),
            items: [
              for (final e in _partners.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value.isEmpty ? e.key : e.value)),
            ],
            onChanged: (v) => setState(() => _customerId = v),
          ),
        ),
        const SizedBox(height: 12),

        // Tarih + Durum
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _labeled(
              'Tarih',
              InkWell(
                onTap: _pickOrderDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18)),
                  child: Text(_orderDate.toIso8601String().split('T').first,
                      style: TextStyle(color: p.onSurface, fontSize: 14)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _labeled(
              'Durum',
              DropdownButtonFormField<String>(
                value: _status,
                isExpanded: true,
                decoration: const InputDecoration(),
                items: const [
                  DropdownMenuItem(value: 'draft', child: Text('Taslak')),
                  DropdownMenuItem(value: 'confirmed', child: Text('Onaylandı')),
                ],
                onChanged: (v) => setState(() => _status = v ?? 'confirmed'),
              ),
            ),
          ),
        ]),

        // FX kur alani
        if (_currency != 'TRY') ...[
          const SizedBox(height: 12),
          _labeled('Kur (1 $_currency = ? TRY)', _numField(_fxC, 'Kur')),
          if (_fxRate > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('TRY karşılığı: ${money(_grand * _fxRate)}',
                  style: TextStyle(fontSize: 12, color: p.ink3)),
            ),
        ],
        const SizedBox(height: 18),

        // Urunler basligi + doviz secimi
        Row(children: [
          Expanded(child: _sectionLabel('Ürünler')),
          _curButton('TRY'),
          const SizedBox(width: 6),
          _curButton('USD'),
          const SizedBox(width: 6),
          _curButton('EUR'),
        ]),
        const SizedBox(height: 12),

        if (_items.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line2),
            ),
            child: Text('Henüz ürün eklenmedi',
                style: TextStyle(fontSize: 13, color: p.ink3)),
          ),
        for (final row in _items) _itemCard(row),
        const SizedBox(height: 4),

        // Urun ekle
        GestureDetector(
          onTap: () => setState(() => _items.add(_ItemRow())),
          child: Container(
            padding: const EdgeInsets.all(12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.primaryTint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.add, size: 16, color: p.primaryInk),
              const SizedBox(width: 7),
              Text('Ürün ekle',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13, color: p.primaryInk)),
            ]),
          ),
        ),
        const SizedBox(height: 14),

        // Toplamlar
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(children: [
            _totRow('Ara toplam', _subtotal),
            const SizedBox(height: 4),
            _totRow('KDV', _taxTotal),
            Divider(color: p.line, height: 18),
            _totRow('Genel toplam', _grand, bold: true),
          ]),
        ),
        const SizedBox(height: 18),

        // Odeme plani
        _sectionLabel('Ödeme planı'),
        const SizedBox(height: 10),
        Row(children: [
          _payButton(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Tek çekim',
              sel: tekSel,
              onTap: _singleInstallment),
          const SizedBox(width: 8),
          _payButton(
              icon: Icons.event_repeat_outlined,
              label: 'Vadeli',
              sel: vadeliSel,
              onTap: _splitMonthly),
        ]),
        if (!hasInsts) ...[
          const SizedBox(height: 8),
          Text('Boş bırakılırsa tek taksit oluşturulur.',
              style: TextStyle(color: p.ink3, fontSize: 12)),
        ],
        if (hasInsts) ...[
          const SizedBox(height: 12),
          Text('Ödeme takvimi',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink3)),
          const SizedBox(height: 8),
          for (var i = 0; i < _insts.length; i++) _instCard(i),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _insts.add(_InstRow(_orderDate))),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Taksit ekle'),
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Aciklama
        _sectionLabel('Açıklama'),
        const SizedBox(height: 8),
        TextField(
          controller: _notes,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Sipariş için açıklama'),
        ),

        // Mobil: Iptal / Kaydet (web'de footer kullanilir)
        if (!isWide(context)) ...[
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => context.goOrders(),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.line2),
                  ),
                  child: Text('İptal',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14.5, color: p.ink2)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: _submitting ? null : _submit,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Kaydet',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: Colors.white)),
                ),
              ),
            ),
          ]),
        ],
      ],
    );
  }

  Widget _totRow(String label, double value, {bool bold = false}) {
    final p = context.palette;
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label,
          style: TextStyle(
              color: bold ? p.onSurface : p.ink3,
              fontSize: bold ? 14.5 : 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
      Text(money(value, currency: _currency),
          style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              fontSize: bold ? 19 : 14,
              color: bold ? p.primaryInk : p.onSurface)),
    ]);
  }

  Widget _itemCard(_ItemRow row) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: row.productId,
              isExpanded: true,
              decoration: const InputDecoration(hintText: 'Ürün seçin', isDense: true),
              items: [
                for (final pr in _products)
                  DropdownMenuItem(
                      value: pr['id'].toString(),
                      child: Text((pr['name'] ?? '').toString())),
              ],
              onChanged: (v) => _pickProduct(row, v),
            ),
          ),
          if (_items.length > 1) ...[
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => setState(() {
                _items.remove(row);
                row.dispose();
              }),
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.line2),
                ),
                child: Icon(Icons.delete_outline, size: 18, color: p.ink3),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _labeled('Miktar', _numField(row.qtyC, 'Miktar'))),
          const SizedBox(width: 10),
          Expanded(child: _labeled('Birim fiyat', _numField(row.priceC, 'Fiyat'))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _labeled('İskonto', _numField(row.discountC, 'İskonto'))),
          const SizedBox(width: 10),
          Expanded(child: _labeled('KDV %', _numField(row.taxC, 'KDV'))),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.only(top: 9),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: p.line)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Satır tutarı', style: TextStyle(fontSize: 12, color: p.ink3)),
            Text(money(row.base + row.taxAmount, currency: _currency),
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 15, color: p.onSurface)),
          ]),
        ),
      ]),
    );
  }

  Widget _numField(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        decoration: InputDecoration(hintText: label, isDense: true),
        onChanged: (_) => setState(() {}),
      );

  Widget _instCard(int i) {
    final p = context.palette;
    final row = _insts[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: p.line2),
      ),
      child: Row(children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.primaryTint,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('${i + 1}',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 11.5, color: p.primaryInk)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: InkWell(
            onTap: () => _pickInstDate(row),
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Vade', isDense: true),
              child: Text(row.dueDate.toIso8601String().split('T').first,
                  style: TextStyle(color: p.onSurface, fontSize: 13)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: _numField(row.amountC, 'Tutar')),
        GestureDetector(
          onTap: () => setState(() {
            _insts.removeAt(i);
            row.dispose();
          }),
          child: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Icon(Icons.delete_outline, size: 20, color: p.ink3),
          ),
        ),
      ]),
    );
  }
}
