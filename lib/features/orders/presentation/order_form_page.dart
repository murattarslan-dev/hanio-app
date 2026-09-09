import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

/// Sipariş kalemi: ürün + miktar + satır iskontosu (%).
/// Birim fiyat, KDV ve kampanya oranı seçili üründen gelir.
class _ItemRow {
  String? productId;
  final qtyC = TextEditingController(text: '1');
  final discC = TextEditingController(); // İskonto (%)

  double get qty => double.tryParse(unformatInput(qtyC.text)) ?? 0;
  double get lineDisc => double.tryParse(unformatInput(discC.text)) ?? 0;

  void dispose() {
    qtyC.dispose();
    discC.dispose();
  }
}

class _OrderFormPageState extends State<OrderFormPage> {
  final _repo = OrderRepository();

  List<Map<String, dynamic>> _allPartners = const [];
  List<Map<String, dynamic>> _products = const [];
  bool _loading = true;

  String _direction = 'sale'; // sale | purchase
  String? _customerId;

  // Yetkili kişi (baglanti)
  List<Map<String, dynamic>> _contacts = const [];
  bool _contactsLoading = false;
  int _contactIdx = 0;

  DateTime _orderDate = DateTime.now();
  String _currency = 'TRY';
  final _fxC = TextEditingController();
  Map<String, double> _rates = const {};
  static const _status = 'draft'; // durum: statik taslak

  final List<_ItemRow> _items = [_ItemRow()];

  String _pay = 'tek'; // tek | vadeli
  int _installments = 3;
  final _instC = TextEditingController(text: '3');

  bool _noteOpen = false;
  final _notes = TextEditingController();

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final partners = await _repo.partnersFull();
      final pr = await _repo.products();
      Map<String, double> rates = const {};
      try {
        rates = await _repo.latestRates();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _allPartners = partners;
        _products = pr;
        _rates = rates;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack(apiErrorMessage(e));
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    _fxC.dispose();
    _instC.dispose();
    for (final it in _items) {
      it.dispose();
    }
    super.dispose();
  }

  // ---------- partner / kişi ----------

  /// Yöne göre partner listesi: Satış → müşteri, Alış → tedarikçi.
  List<Map<String, dynamic>> get _dirPartners {
    final wantCustomer = _direction == 'sale';
    final filtered = _allPartners.where((m) {
      final isC = m['is_customer'] == true;
      final isS = m['is_supplier'] == true;
      if (!isC && !isS) return true; // etiketsiz kayıtları gizleme
      return wantCustomer ? isC : isS;
    }).toList();
    return filtered;
  }

  void _setDirection(String v) {
    if (_direction == v) return;
    setState(() {
      _direction = v;
      // Seçili partner yeni yönde yoksa sıfırla.
      final stillThere = _dirPartners.any((m) => m['id'].toString() == _customerId);
      if (!stillThere) {
        _customerId = null;
        _contacts = const [];
        _contactIdx = 0;
      }
    });
  }

  /// Seçili yetkili kişinin güvenli indeksi (liste değişince taşmasın).
  int get _ci => _contacts.isEmpty
      ? 0
      : (_contactIdx < 0 ? 0 : (_contactIdx >= _contacts.length ? _contacts.length - 1 : _contactIdx));

  Future<void> _onPartner(String? id) async {
    setState(() {
      _customerId = id;
      _contacts = const [];
      _contactIdx = 0;
    });
    if (id == null) return;
    setState(() => _contactsLoading = true);
    try {
      final c = await _repo.contacts(id);
      if (!mounted) return;
      setState(() {
        _contacts = c;
        _contactsLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _contactsLoading = false);
    }
  }

  // ---------- para / kur ----------

  double get _fxRate {
    if (_currency == 'TRY') return 1;
    return double.tryParse(unformatInput(_fxC.text)) ?? 0;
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

  void _onCurrency(String c) {
    setState(() {
      _currency = c;
      if (_currency == 'TRY') {
        _fxC.text = '';
      } else {
        final r = _rates[_currency] ?? 0;
        if (r > 0) _fxC.text = numToInput(double.parse(r.toStringAsFixed(4)));
      }
    });
  }

  // ---------- ürün / hesap ----------

  Map<String, dynamic> _product(_ItemRow row) =>
      _products.firstWhere((e) => e['id'].toString() == row.productId, orElse: () => const {});

  /// 1 birim [cur] = ? TRY. TRY için 1, döviz için güncel kur.
  double _rateToTry(String cur) {
    final c = cur.trim().toUpperCase();
    if (c.isEmpty || c == 'TRY') return 1;
    return _rates[c] ?? 0;
  }

  /// Ürünün birim satış fiyatı — formda seçili para birimine çevrilmiş.
  /// Ürün $10 (USD) ve form TRY ise → 342,50 TRY; ürün 342,50 TRY ve form
  /// USD ise → 10 USD. Kur yoksa ham fiyata düşer.
  double _unit(_ItemRow row) {
    final prod = _product(row);
    final raw = parseNum(prod['price']) ?? 0;
    if (raw == 0) return 0;
    final prodRate = _rateToTry((prod['currency'] ?? 'TRY').toString()); // ürün→TRY
    final formRate = _fxRate; // form→TRY (TRY için 1, döviz için _fxC)
    if (prodRate <= 0 || formRate <= 0) return raw;
    return raw * prodRate / formRate;
  }

  double _taxRate(_ItemRow row) => parseNum(_product(row)['tax_rate']) ?? 0;
  double _campaign(_ItemRow row) => parseNum(_product(row)['discount_rate']) ?? 0;
  double _discountedUnit(_ItemRow row) => _unit(row) * (1 - _campaign(row) / 100);

  /// Satır matrahı (KDV hariç): kampanyalı birim × miktar × (1 - satır iskonto %).
  double _base(_ItemRow row) => _discountedUnit(row) * row.qty * (1 - row.lineDisc / 100);
  double _tax(_ItemRow row) => _base(row) * _taxRate(row) / 100;

  double get _subtotal => _items.fold(0, (s, it) => s + _base(it));
  double get _taxTotal => _items.fold(0, (s, it) => s + _tax(it));
  double get _grand => _subtotal + _taxTotal;

  void _pickProduct(_ItemRow row, String? id) => setState(() => row.productId = id);

  // ---------- ödeme planı ----------

  int get _planCount => _pay == 'vadeli' ? (_installments < 1 ? 1 : _installments) : 1;

  List<({int no, DateTime due, double amount})> get _plan {
    final n = _planCount;
    final per = double.parse((_grand / n).toStringAsFixed(2));
    return [
      for (var i = 0; i < n; i++)
        (
          no: i + 1,
          due: DateTime(_orderDate.year, _orderDate.month + i + 1, _orderDate.day),
          amount: i == n - 1 ? double.parse((_grand - per * (n - 1)).toStringAsFixed(2)) : per,
        ),
    ];
  }

  // ---------- barkod ----------

  Future<void> _scanBarcode() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Barkod ile ekle'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'Barkod numarası'),
          onSubmitted: (_) => Navigator.pop(ctx, ctrl.text.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Ekle')),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    final match = _products.firstWhere(
      (p) => (p['barcode'] ?? '').toString() == code,
      orElse: () => const {},
    );
    if (match.isEmpty) {
      _snack('Barkod eşleşmedi: $code');
      return;
    }
    setState(() {
      // Boş bir satır varsa ona koy, yoksa yeni satır ekle.
      final empty = _items.where((it) => it.productId == null).toList();
      final row = empty.isNotEmpty ? empty.first : (_ItemRow()..qtyC.text = '1');
      if (empty.isEmpty) _items.add(row);
      row.productId = match['id'].toString();
    });
  }

  // ---------- kaydet ----------

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  String _iso(DateTime d) => '${d.toIso8601String().split('T').first}T00:00:00Z';

  Future<void> _submit() async {
    if (_customerId == null) {
      return _snack(_direction == 'purchase' ? 'Tedarikçi seç' : 'Müşteri seç');
    }
    final validItems = _items.where((it) => it.qty > 0 && it.productId != null).toList();
    if (validItems.isEmpty) return _snack('En az bir ürün seç');
    if (_currency != 'TRY' && _fxRate <= 0) return _snack('Kur girin');

    final body = <String, dynamic>{
      'customer_id': _customerId,
      if (_contacts.isNotEmpty) 'contact_id': _contacts[_ci]['id'],
      'direction': _direction,
      'currency': _currency,
      if (_currency != 'TRY') 'fx_rate_to_try': _fxRate,
      'order_date': _iso(_orderDate),
      'status': _status,
      if (_noteOpen && _notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      'items': [
        for (final it in validItems)
          {
            'product_id': it.productId,
            'name_snapshot': (_product(it)['name'] ?? '').toString(),
            'quantity': it.qty,
            'unit_price': _unit(it),
            // Kampanya + satır iskontosu mutlak indirim olarak katlanır:
            // base = qty*unit_price - discount  (backend ile birebir).
            'discount': double.parse((it.qty * _unit(it) - _base(it)).toStringAsFixed(2)),
            'tax_rate': _taxRate(it),
          },
      ],
      if (_pay == 'vadeli')
        'installments': [
          for (final p in _plan) {'seq': p.no, 'due_date': _iso(p.due), 'amount': p.amount},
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

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (isWide(context)) {
      return Column(children: [
        _webHeader(context),
        Expanded(
          child: Column(children: [
            Expanded(child: _formList(context)),
            _footer(context),
          ]),
        ),
      ]);
    }
    return Scaffold(body: _formList(context));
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
        IconButton(icon: Icon(Icons.close, color: p.ink3), onPressed: () => context.goOrders()),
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

  // ---------- form gövdesi ----------

  Widget _formList(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // İşlem türü: Satış / Alış
              Row(children: [
                _dirButton(icon: Icons.trending_up, label: 'Satış', value: 'sale'),
                const SizedBox(width: 8),
                _dirButton(icon: Icons.trending_down, label: 'Alış', value: 'purchase'),
              ]),
              const SizedBox(height: 14),

              // Partner
              _labeled(
                _direction == 'purchase' ? 'Tedarikçi' : 'Müşteri',
                _dropdown<String>(
                  value: _customerId,
                  hint: 'Seçin…',
                  items: [
                    for (final m in _dirPartners)
                      DropdownMenuItem(
                        value: m['id'].toString(),
                        child: Text((m['name'] ?? '').toString(), overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: _onPartner,
                ),
              ),
              const SizedBox(height: 12),

              // Yetkili kişi
              _labeled('Yetkili kişi', _contactField()),
              const SizedBox(height: 12),

              // Tarih
              _labeled('Tarih', _dateField()),
              const SizedBox(height: 18),

              // Ürünler başlığı + döviz seçimi
              Row(children: [
                Expanded(child: _sectionLabel('Ürünler')),
                _curButton('TRY'),
                const SizedBox(width: 6),
                _curButton('USD'),
                const SizedBox(width: 6),
                _curButton('EUR'),
              ]),

              // Kur alanı (yalnız döviz seçiliyse)
              if (_currency != 'TRY') ...[
                const SizedBox(height: 12),
                _labeled('Kur (1 $_currency = ? TRY)', _numField(_fxC, 'Kur')),
                if (_fxRate > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('TRY karşılığı: ${money(_grand * _fxRate)}',
                        style: TextStyle(fontSize: 12, color: context.palette.ink3)),
                  ),
              ],
              const SizedBox(height: 12),

              if (_items.isEmpty) _emptyProducts(),
              for (final row in _items) _itemCard(row),
              const SizedBox(height: 2),

              // Ürün ekle + Barkod
              Row(children: [
                Expanded(child: _addProductButton()),
                const SizedBox(width: 8),
                Expanded(child: _barcodeButton()),
              ]),
              const SizedBox(height: 14),

              // Toplamlar
              _totalsCard(),
              const SizedBox(height: 18),

              // Ödeme planı
              _sectionLabel('Ödeme planı'),
              const SizedBox(height: 10),
              Row(children: [
                _payButton(icon: Icons.account_balance_wallet_outlined, label: 'Tek çekim', value: 'tek'),
                const SizedBox(width: 8),
                _payButton(icon: Icons.event_repeat_outlined, label: 'Vadeli', value: 'vadeli'),
              ]),
              if (_pay == 'vadeli') ...[
                const SizedBox(height: 12),
                _labeled('Taksit sayısı', _installmentField()),
                const SizedBox(height: 10),
                _installmentChips(),
              ],
              const SizedBox(height: 14),

              // Ödeme takvimi
              Text('Ödeme takvimi',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.palette.ink3)),
              const SizedBox(height: 8),
              _planList(),
              const SizedBox(height: 16),

              // Açıklama (aç/kapa)
              _noteSection(),

              // Mobil aksiyon: İptal / Kaydet
              if (!isWide(context)) ...[
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: _cancelButton()),
                  const SizedBox(width: 10),
                  Expanded(child: _saveButton()),
                ]),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  // ---------- alt widget'lar ----------

  Widget _dirButton({required IconData icon, required String label, required String value}) {
    final p = context.palette;
    final sel = _direction == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => _setDirection(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: sel ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 17, color: sel ? Colors.white : p.ink2),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14, color: sel ? Colors.white : p.ink2)),
          ]),
        ),
      ),
    );
  }

  Widget _contactField() {
    final p = context.palette;
    if (_customerId == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2, style: BorderStyle.solid),
        ),
        child: Text('Önce firma seçin', style: TextStyle(fontSize: 13, color: p.ink3)),
      );
    }
    if (_contactsLoading) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          SizedBox(
              height: 15, width: 15, child: CircularProgressIndicator(strokeWidth: 2, color: p.ink3)),
          const SizedBox(width: 10),
          Text('Yükleniyor…', style: TextStyle(fontSize: 13, color: p.ink3)),
        ]),
      );
    }
    if (_contacts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Text('Kayıtlı yetkili yok', style: TextStyle(fontSize: 13, color: p.ink3)),
      );
    }
    return _dropdown<int>(
      value: _ci,
      items: [
        for (var i = 0; i < _contacts.length; i++)
          DropdownMenuItem(
            value: i,
            child: Text(_contactLabel(_contacts[i]), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => _contactIdx = v ?? 0),
    );
  }

  String _contactLabel(Map<String, dynamic> c) {
    final name = (c['name'] ?? '').toString();
    final title = (c['title'] ?? '').toString();
    return title.isEmpty ? name : '$name — $title';
  }

  Widget _dateField() {
    final p = context.palette;
    return InkWell(
      onTap: _pickOrderDate,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Expanded(
            child: Text(_planDate(_orderDate), style: TextStyle(fontSize: 14, color: p.onSurface)),
          ),
          Icon(Icons.calendar_today_outlined, size: 17, color: p.ink3),
        ]),
      ),
    );
  }

  Widget _curButton(String c) {
    final p = context.palette;
    final sel = _currency == c;
    return GestureDetector(
      onTap: () => _onCurrency(c),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: sel ? p.primaryTint : p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: sel ? p.primary : p.line2),
        ),
        child: Text(c,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: sel ? p.primaryInk : p.ink2)),
      ),
    );
  }

  Widget _emptyProducts() {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Text('Henüz ürün eklenmedi', style: TextStyle(fontSize: 13, color: p.ink3)),
    );
  }

  Widget _itemCard(_ItemRow row) {
    final p = context.palette;
    final hasProduct = row.productId != null;
    final campaign = _campaign(row);
    final hasCampaign = hasProduct && campaign > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Column(children: [
        // Ürün seçimi + kampanya + sil
        Row(children: [
          Expanded(
            child: _dropdown<String>(
              value: row.productId,
              hint: 'Ürün seçin',
              filled: p.surface,
              items: [
                for (final pr in _products)
                  DropdownMenuItem(
                    value: pr['id'].toString(),
                    child: Text((pr['name'] ?? '').toString(), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => _pickProduct(row, v),
            ),
          ),
          if (hasCampaign) ...[
            const SizedBox(width: 8),
            _campaignBadge(campaign),
          ],
          if (_items.length > 1) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() {
                _items.remove(row);
                row.dispose();
              }),
              child: Container(
                width: 36,
                height: 36,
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
        // Birim fiyat (üründen)
        if (hasProduct) ...[
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Birim fiyat', style: TextStyle(fontSize: 12.5, color: p.ink3, fontWeight: FontWeight.w600)),
            Row(children: [
              if (hasCampaign)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    money(_unit(row), currency: _currency),
                    style: TextStyle(
                        fontSize: 13,
                        color: p.ink3,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.lineThrough),
                  ),
                ),
              Text(money(_discountedUnit(row), currency: _currency),
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.onSurface)),
            ]),
          ]),
        ],
        const SizedBox(height: 12),
        // Miktar + İskonto (%)
        Row(children: [
          Expanded(child: _labeledSm('Miktar', _numField(row.qtyC, 'Miktar', dense: true))),
          const SizedBox(width: 10),
          Expanded(child: _labeledSm('İskonto (%)', _numField(row.discC, '0', dense: true))),
        ]),
        const SizedBox(height: 12),
        // Satır tutarı
        Container(
          padding: const EdgeInsets.only(top: 9),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Satır tutarı', style: TextStyle(fontSize: 12, color: p.ink3)),
            Text(money(_base(row) + _tax(row), currency: _currency),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: p.onSurface)),
          ]),
        ),
      ]),
    );
  }

  Widget _campaignBadge(double rate) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: p.accentBg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.sell_outlined, size: 12, color: p.accentInk),
        const SizedBox(width: 4),
        Text('%${qty(rate)} kampanya',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.accentInk)),
      ]),
    );
  }

  Widget _addProductButton() {
    final p = context.palette;
    return GestureDetector(
      onTap: () => setState(() => _items.add(_ItemRow())),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.primaryTint, borderRadius: BorderRadius.circular(11)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.add, size: 16, color: p.primaryInk),
          const SizedBox(width: 7),
          Text('Ürün ekle',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: p.primaryInk)),
        ]),
      ),
    );
  }

  Widget _barcodeButton() {
    final p = context.palette;
    return GestureDetector(
      onTap: _scanBarcode,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.qr_code_scanner, size: 16, color: p.ink2),
          const SizedBox(width: 7),
          Text('Barkod',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: p.ink2)),
        ]),
      ),
    );
  }

  Widget _totalsCard() {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(children: [
        _totRow('Ara toplam', _subtotal),
        const SizedBox(height: 6),
        _totRow('KDV', _taxTotal),
        Divider(color: p.line, height: 20),
        _totRow('Genel toplam', _grand, bold: true),
      ]),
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

  Widget _payButton({required IconData icon, required String label, required String value}) {
    final p = context.palette;
    final sel = _pay == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _pay = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: sel ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: sel ? Colors.white : p.ink2),
            const SizedBox(width: 7),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 13, color: sel ? Colors.white : p.ink2)),
          ]),
        ),
      ),
    );
  }

  Widget _installmentField() {
    final p = context.palette;
    return TextField(
      controller: _instC,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: TextStyle(fontSize: 14, color: p.onSurface),
      decoration: _inputDec('Taksit sayısı'),
      onChanged: (v) => setState(() => _installments = int.tryParse(v) ?? 1),
    );
  }

  Widget _installmentChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final n in const [2, 3, 6, 9, 12]) _instChip(n)],
    );
  }

  Widget _instChip(int n) {
    final p = context.palette;
    final sel = _installments == n;
    return GestureDetector(
      onTap: () => setState(() {
        _installments = n;
        _instC.text = '$n';
        _instC.selection = TextSelection.collapsed(offset: _instC.text.length);
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: sel ? p.primary : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: sel ? p.primary : p.line2),
        ),
        child: Text('$n taksit',
            style: TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : p.ink2)),
      ),
    );
  }

  Widget _planList() {
    final p = context.palette;
    final plan = _plan;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (var i = 0; i < plan.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              border: i == plan.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: p.line)),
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
                child: Text('${plan[i].no}',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: p.primaryInk)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_planDate(plan[i].due),
                    style: TextStyle(fontSize: 13, color: p.ink2)),
              ),
              Text(money(plan[i].amount, currency: _currency),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: p.onSurface)),
            ]),
          ),
      ]),
    );
  }

  static const _months = [
    'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'
  ];
  String _planDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

  Widget _noteSection() {
    final p = context.palette;
    if (!_noteOpen) {
      return Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: () => setState(() => _noteOpen = true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: p.line2),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.add, size: 15, color: p.ink2),
              const SizedBox(width: 8),
              Text('Açıklama ekle',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink2)),
            ]),
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: _sectionLabel('Açıklama')),
        GestureDetector(
          onTap: () => setState(() {
            _noteOpen = false;
            _notes.clear();
          }),
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.close, size: 15, color: p.ink3),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      TextField(
        controller: _notes,
        maxLines: 3,
        style: TextStyle(fontSize: 14, color: p.onSurface),
        decoration: _inputDec('Sipariş için açıklama'),
      ),
    ]);
  }

  Widget _cancelButton() {
    final p = context.palette;
    return GestureDetector(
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
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: p.ink2)),
      ),
    );
  }

  Widget _saveButton() {
    final p = context.palette;
    return GestureDetector(
      onTap: _submitting ? null : _submit,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(12)),
        child: _submitting
            ? const SizedBox(
                height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Kaydet',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: Colors.white)),
      ),
    );
  }

  // ---------- ortak küçük parçalar ----------

  Widget _sectionLabel(String t) {
    final p = context.palette;
    return Text(t.toUpperCase(),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: p.ink3));
  }

  Widget _labeled(String label, Widget field) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.ink2)),
      ),
      field,
    ]);
  }

  Widget _labeledSm(String label, Widget field) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.ink3)),
      ),
      field,
    ]);
  }

  InputDecoration _inputDec(String? hint, {Color? fill}) {
    final p = context.palette;
    OutlineInputBorder b(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: c));
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: p.ink3, fontSize: 14),
      filled: true,
      fillColor: fill ?? p.surfaceAlt,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      enabledBorder: b(p.line2),
      border: b(p.line2),
      focusedBorder: b(p.primary),
    );
  }

  Widget _dropdown<T>({
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    String? hint,
    Color? filled,
  }) {
    final p = context.palette;
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      icon: Icon(Icons.expand_more, size: 20, color: p.ink3),
      style: TextStyle(fontSize: 14, color: p.onSurface),
      dropdownColor: p.surface,
      decoration: _inputDec(null, fill: filled),
      hint: hint == null ? null : Text(hint, style: TextStyle(color: p.ink3, fontSize: 14)),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _numField(TextEditingController c, String hint, {bool dense = false}) {
    final p = context.palette;
    return TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [ThousandsInputFormatter()],
      style: TextStyle(fontSize: 14, color: p.onSurface),
      decoration: _inputDec(hint, fill: dense ? p.surface : null),
      onChanged: (_) => setState(() {}),
    );
  }
}
