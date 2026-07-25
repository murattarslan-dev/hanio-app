import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../payments_module.dart';
import 'payments_list_page.dart' show paymentMethodLabels;

class PaymentFormPage extends StatefulWidget {
  const PaymentFormPage({super.key});

  @override
  State<PaymentFormPage> createState() => _PaymentFormPageState();
}

class _Alloc {
  final Map<String, dynamic> inst;
  final TextEditingController amountC = TextEditingController();
  _Alloc(this.inst);
  double get remaining => (inst['remaining'] is num) ? (inst['remaining'] as num).toDouble() : 0;
  double get amount => double.tryParse(unformatInput(amountC.text)) ?? 0;
  void dispose() => amountC.dispose();
}

class _PaymentFormPageState extends State<PaymentFormPage> {
  final _repo = PaymentRepository();

  Map<String, String> _partners = {};
  List<Map<String, dynamic>> _accounts = const [];
  bool _loading = true;

  String? _customerId;
  String _direction = 'in'; // in (tahsilat) | out (odeme)
  final _amountC = TextEditingController();
  String _method = 'cash';
  String _currency = 'TRY';
  final _fxC = TextEditingController();
  Map<String, double> _rates = const {};
  String? _accountId;
  DateTime _receivedAt = DateTime.now();
  final _refC = TextEditingController();
  final _noteC = TextEditingController();
  List<_Alloc> _allocs = [];
  bool _loadingInst = false;

  // cek alanlari
  final _checkNoC = TextEditingController();
  final _bankC = TextEditingController();
  final _drawerC = TextEditingController();
  DateTime? _checkDue;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await _repo.partnerNames();
      final acc = await _repo.cashAccounts();
      Map<String, double> rates = const {};
      try {
        rates = await _repo.latestRates();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _partners = p;
        _accounts = acc;
        _rates = rates;
        if (acc.isNotEmpty) _accountId = acc.first['id'].toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack(apiErrorMessage(e));
    }
  }

  double get _fxRate {
    if (_currency == 'TRY') return 1;
    return double.tryParse(unformatInput(_fxC.text)) ?? 0;
  }

  void _onCurrency(String v) {
    setState(() {
      _currency = v;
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
    _amountC.dispose();
    _fxC.dispose();
    _refC.dispose();
    _noteC.dispose();
    _checkNoC.dispose();
    _bankC.dispose();
    _drawerC.dispose();
    for (final a in _allocs) {
      a.dispose();
    }
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  double get _amount => double.tryParse(unformatInput(_amountC.text)) ?? 0;
  double get _allocated => _allocs.fold(0, (s, a) => s + a.amount);

  Future<void> _onCustomer(String? id) async {
    setState(() {
      _customerId = id;
      _loadingInst = true;
      for (final a in _allocs) {
        a.dispose();
      }
      _allocs = [];
    });
    if (id == null) {
      setState(() => _loadingInst = false);
      return;
    }
    try {
      final insts = await _repo.openInstallments(id);
      if (!mounted) return;
      setState(() {
        _allocs = insts.map((e) => _Alloc(e)).toList();
        _loadingInst = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingInst = false);
      _snack(apiErrorMessage(e));
    }
  }

  /// Girilen tutari en eski taksitten baslayarak dagitir.
  void _distribute() {
    var left = _amount;
    for (final a in _allocs) {
      if (left <= 0) {
        a.amountC.text = '';
        continue;
      }
      final take = left >= a.remaining ? a.remaining : left;
      a.amountC.text = numToInput(double.parse(take.toStringAsFixed(2)));
      left -= take;
    }
    setState(() {});
  }

  Future<void> _pickDate(bool checkDue) async {
    final init = checkDue ? (_checkDue ?? DateTime.now()) : _receivedAt;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() {
        if (checkDue) {
          _checkDue = d;
        } else {
          _receivedAt = d;
        }
      });
    }
  }

  String _iso(DateTime d) => '${d.toIso8601String().split('T').first}T00:00:00Z';

  Future<void> _submit() async {
    if (_customerId == null) return _snack(_direction == 'out' ? 'Tedarikçi seç' : 'Müşteri seç');
    if (_amount <= 0) return _snack('Tutar gir');
    if (_currency != 'TRY' && _fxRate <= 0) return _snack('Kur girin');
    if (_allocated - _amount > 0.05) {
      return _snack('Dagitim (${money(_allocated)}) tutardan (${money(_amount)}) fazla olamaz');
    }
    final allocations = [
      for (final a in _allocs)
        if (a.amount > 0) {'installment_id': a.inst['id'], 'amount': a.amount},
    ];
    final body = <String, dynamic>{
      'customer_id': _customerId,
      'direction': _direction,
      'method': _method,
      'amount': _amount,
      'currency': _currency,
      if (_currency != 'TRY') 'fx_rate_to_try': _fxRate,
      if (_accountId != null) 'target_account_id': _accountId,
      'received_at': _iso(_receivedAt),
      if (_refC.text.trim().isNotEmpty) 'reference_no': _refC.text.trim(),
      if (_noteC.text.trim().isNotEmpty) 'note': _noteC.text.trim(),
      if (allocations.isNotEmpty) 'allocations': allocations,
      if (_method == 'check')
        'check': {
          if (_checkNoC.text.trim().isNotEmpty) 'check_no': _checkNoC.text.trim(),
          if (_bankC.text.trim().isNotEmpty) 'bank_name': _bankC.text.trim(),
          if (_drawerC.text.trim().isNotEmpty) 'drawer_name': _drawerC.text.trim(),
          if (_checkDue != null) 'due_date': _iso(_checkDue!),
          'amount': _amount,
        },
    };

    setState(() => _submitting = true);
    try {
      await _repo.create(body);
      if (mounted) context.goPayments();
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
    final content = Column(children: [
      Expanded(child: _formList(context)),
      _footer(context),
    ]);
    if (isWide(context)) {
      return Column(children: [_webHeader(context), Expanded(child: content)]);
    }
    return Scaffold(
      body: content,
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
        Text(_direction == 'out' ? 'Yeni ödeme' : 'Yeni tahsilat',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.onSurface)),
        const Spacer(),
        IconButton(
          icon: Icon(Icons.close, color: p.ink2),
          onPressed: () => context.goPayments(),
        ),
      ]),
    );
  }

  // ---- ortak stil yardimcilari (tasarim input stili) ----

  Widget _sectionLabel(String t) {
    final p = context.palette;
    return Text(t.toUpperCase(),
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: p.ink3));
  }

  Widget _fieldLabel(String t) {
    final p = context.palette;
    return Text(t,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.ink2));
  }

  Widget _labeled(String label, Widget child) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel(label),
          const SizedBox(height: 6),
          child,
        ],
      );

  InputDecoration _dec({String? hint}) {
    final p = context.palette;
    return InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: p.surfaceAlt,
      hintStyle: TextStyle(color: p.ink3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: p.line2)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: p.line2)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: p.primary, width: 1.5)),
    );
  }

  /// Iki secenekli, esit genislikte segment cipleri (Tahsilat/Odeme gibi).
  Widget _segChip({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: selected ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: selected ? p.onPrimary : p.ink2),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: selected ? p.onPrimary : p.ink2)),
          ]),
        ),
      ),
    );
  }

  /// Sarilabilir kucuk secim cipi (yontem, doviz gibi).
  Widget _pill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? p.primary : p.line2),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected ? p.onPrimary : p.ink2)),
      ),
    );
  }

  Widget _dateField(String text, VoidCallback onTap) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Expanded(child: Text(text, style: TextStyle(fontSize: 14, color: p.onSurface))),
          Icon(Icons.calendar_today_outlined, size: 18, color: p.ink3),
        ]),
      ),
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
                Text('Dağıtılan: ${money(_allocated, currency: _currency)}',
                    style: TextStyle(color: p.ink3, fontSize: 12)),
                const SizedBox(height: 2),
                Text(money(_amount, currency: _currency),
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800, color: p.primaryInk)),
              ]),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () => context.goPayments(),
              style: OutlinedButton.styleFrom(
                foregroundColor: p.ink2,
                side: BorderSide(color: p.line2),
                backgroundColor: p.surfaceAlt,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
              child: const Text('İptal'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Kaydet'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _formList(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
      children: [
        // Yon secimi (Tahsilat / Odeme)
        Row(children: [
          _segChip(
            icon: Icons.south_west,
            label: 'Tahsilat',
            selected: _direction == 'in',
            onTap: () => setState(() => _direction = 'in'),
          ),
          const SizedBox(width: 8),
          _segChip(
            icon: Icons.north_east,
            label: 'Ödeme',
            selected: _direction == 'out',
            onTap: () => setState(() => _direction = 'out'),
          ),
        ]),
        const SizedBox(height: 14),

        // Partner
        _labeled(
          _direction == 'out' ? 'Tedarikçi' : 'Müşteri',
          DropdownButtonFormField<String>(
            value: _customerId,
            isExpanded: true,
            decoration: _dec(hint: 'Seçin…'),
            items: [
              for (final e in _partners.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value.isEmpty ? e.key : e.value)),
            ],
            onChanged: _onCustomer,
          ),
        ),
        const SizedBox(height: 12),

        // Tutar
        _labeled('Tutar', _numField(_amountC, 'Tutar')),
        const SizedBox(height: 12),

        // Doviz cipleri
        _labeled(
          'Döviz',
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in const ['TRY', 'USD', 'EUR'])
                _pill(label: c, selected: _currency == c, onTap: () => _onCurrency(c)),
            ],
          ),
        ),
        if (_currency != 'TRY') ...[
          const SizedBox(height: 12),
          _labeled('Kur (1 $_currency = ? TRY)', _numField(_fxC, 'Kur')),
          if (_fxRate > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('TRY karşılığı: ${money(_amount * _fxRate)}',
                  style: TextStyle(fontSize: 12, color: p.ink3)),
            ),
        ],
        const SizedBox(height: 12),

        // Yontem cipleri
        _sectionLabel('Yöntem'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in paymentMethodLabels.entries)
              _pill(
                label: e.value,
                selected: _method == e.key,
                onTap: () => setState(() => _method = e.key),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Kasa/Hesap
        _labeled(
          'Kasa/Hesap',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                value: _accountId,
                isExpanded: true,
                decoration: _dec(hint: 'Seçilmedi'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Seçilmedi')),
                  for (final a in _accounts)
                    DropdownMenuItem(
                        value: a['id'].toString(), child: Text((a['name'] ?? '').toString())),
                ],
                onChanged: (v) => setState(() => _accountId = v),
              ),
              if (_accounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Kasa yok — üst menüden ekleyebilirsin',
                      style: TextStyle(fontSize: 12, color: p.ink3)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Tarih
        _labeled('Tarih',
            _dateField(_receivedAt.toIso8601String().split('T').first, () => _pickDate(false))),
        const SizedBox(height: 12),

        // Referans
        _labeled('Referans no', TextField(controller: _refC, decoration: _dec())),
        const SizedBox(height: 12),

        // Not
        _labeled('Not', TextField(controller: _noteC, maxLines: 3, decoration: _dec())),

        // Cek/Senet alanlari
        if (_method == 'check') ...[
          const SizedBox(height: 20),
          _sectionLabel('Çek/Senet'),
          const SizedBox(height: 10),
          _labeled('Çek no', TextField(controller: _checkNoC, decoration: _dec())),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _labeled('Banka', TextField(controller: _bankC, decoration: _dec()))),
            const SizedBox(width: 10),
            Expanded(
                child: _labeled('Keşideci', TextField(controller: _drawerC, decoration: _dec()))),
          ]),
          const SizedBox(height: 12),
          _labeled(
            'Vade',
            _dateField(
              _checkDue == null ? 'Seçilmedi' : _checkDue!.toIso8601String().split('T').first,
              () => _pickDate(true),
            ),
          ),
        ],

        // Acik taksitler / dagitim
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: _sectionLabel('Açık taksitler')),
          if (_allocs.isNotEmpty)
            TextButton.icon(
              onPressed: _distribute,
              icon: const Icon(Icons.auto_fix_high, size: 18),
              label: const Text('Tutarı dağıt'),
            ),
        ]),
        const SizedBox(height: 8),
        if (_customerId == null)
          _hintBox('Önce müşteri seç.')
        else if (_loadingInst)
          const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator())
        else if (_allocs.isEmpty)
          _hintBox('Açık taksit yok.')
        else
          for (final a in _allocs) _allocCard(a),
      ],
    );
  }

  Widget _hintBox(String text) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Text(text,
          textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: p.ink3)),
    );
  }

  Widget _numField(TextEditingController c, String hint) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        decoration: _dec(hint: hint),
        onChanged: (_) => setState(() {}),
      );

  Widget _allocCard(_Alloc a) {
    final p = context.palette;
    final code = (a.inst['order_code'] ?? '').toString();
    final due = (a.inst['due_date'] ?? '').toString().split('T').first;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${code.isEmpty ? 'Sipariş' : code}  ·  ${a.inst['seq'] ?? ''}. taksit',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.onSurface)),
            const SizedBox(height: 3),
            Text('Vade: $due  ·  Kalan: ${money(a.remaining, currency: _currency)}',
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ]),
        ),
        const SizedBox(width: 10),
        SizedBox(width: 120, child: _numField(a.amountC, 'Ödenecek')),
      ]),
    );
  }
}
