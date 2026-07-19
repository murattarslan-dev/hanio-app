import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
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
      if (mounted) context.go('/m/payments');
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
                  title: const Text('Yeni tahsilat'),
                  leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.go('/m/payments'))),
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
        title: Text(_direction == 'out' ? 'Yeni ödeme' : 'Yeni tahsilat'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.go('/m/payments')),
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
        Text(_direction == 'out' ? 'Yeni ödeme' : 'Yeni tahsilat', style: Theme.of(context).textTheme.titleLarge),
        const Spacer(),
        IconButton(icon: const Icon(Icons.close), onPressed: () => context.go('/m/payments')),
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
                Text('Dagitilan: ${money(_allocated, currency: _currency)}',
                    style: TextStyle(color: scheme.outline, fontSize: 12)),
                Text(money(_amount, currency: _currency),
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

  Widget _formList(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'in', label: Text('Tahsilat'), icon: Icon(Icons.south_west, size: 18)),
                    ButtonSegment(value: 'out', label: Text('Ödeme'), icon: Icon(Icons.north_east, size: 18)),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (s) => setState(() => _direction = s.first),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _customerId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: _direction == 'out' ? 'Tedarikçi' : 'Müşteri'),
                  items: [
                    for (final e in _partners.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value.isEmpty ? e.key : e.value)),
                  ],
                  onChanged: _onCustomer,
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _numField(_amountC, 'Tutar')),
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
                      child: Text('TRY karşılığı: ${money(_amount * _fxRate)}',
                          style: TextStyle(fontSize: 12, color: scheme.outline)),
                    ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _method,
                  decoration: const InputDecoration(labelText: 'Yontem'),
                  items: [
                    for (final e in paymentMethodLabels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _method = v ?? 'cash'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _accountId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Kasa/Hesap',
                    helperText: _accounts.isEmpty ? 'Kasa yok — ust menuden ekleyebilirsin' : null,
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Secilmedi')),
                    for (final a in _accounts)
                      DropdownMenuItem(value: a['id'].toString(), child: Text((a['name'] ?? '').toString())),
                  ],
                  onChanged: (v) => setState(() => _accountId = v),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => _pickDate(false),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                        labelText: 'Tarih', suffixIcon: Icon(Icons.calendar_today_outlined, size: 18)),
                    child: Text(_receivedAt.toIso8601String().split('T').first),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(controller: _refC, decoration: const InputDecoration(labelText: 'Referans no')),
                const SizedBox(height: 12),
                TextField(controller: _noteC, maxLines: 2, decoration: const InputDecoration(labelText: 'Not')),

                // Cek alanlari
                if (_method == 'check') ...[
                  const SizedBox(height: 20),
                  Text('Cek/Senet', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  TextField(controller: _checkNoC, decoration: const InputDecoration(labelText: 'Cek no')),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: TextField(controller: _bankC, decoration: const InputDecoration(labelText: 'Banka'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _drawerC, decoration: const InputDecoration(labelText: 'Kesideci'))),
                  ]),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _pickDate(true),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                          labelText: 'Vade', suffixIcon: Icon(Icons.calendar_today_outlined, size: 18)),
                      child: Text(_checkDue == null ? 'Secilmedi' : _checkDue!.toIso8601String().split('T').first),
                    ),
                  ),
                ],

                // Acik taksitler / dagitim
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: Text('Acik taksitler', style: Theme.of(context).textTheme.titleSmall)),
                  if (_allocs.isNotEmpty)
                    TextButton.icon(
                      onPressed: _distribute,
                      icon: const Icon(Icons.auto_fix_high, size: 18),
                      label: const Text('Tutari dagit'),
                    ),
                ]),
                if (_customerId == null)
                  Text('Once musteri sec.', style: TextStyle(color: scheme.outline))
                else if (_loadingInst)
                  const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator())
                else if (_allocs.isEmpty)
                  Text('Acik taksit yok.', style: TextStyle(color: scheme.outline))
                else
                  for (final a in _allocs) _allocCard(a),
                const SizedBox(height: 24),
              ],
            );
  }

  Widget _numField(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        decoration: InputDecoration(labelText: label, isDense: true),
        onChanged: (_) => setState(() {}),
      );

  Widget _allocCard(_Alloc a) {
    final scheme = Theme.of(context).colorScheme;
    final code = (a.inst['order_code'] ?? '').toString();
    final due = (a.inst['due_date'] ?? '').toString().split('T').first;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${code.isEmpty ? 'Siparis' : code}  ·  ${a.inst['seq'] ?? ''}. taksit'),
              Text('Vade: $due  ·  Kalan: ${money(a.remaining, currency: _currency)}',
                  style: TextStyle(fontSize: 12, color: scheme.outline)),
            ]),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 120, child: _numField(a.amountC, 'Odenecek')),
        ]),
      ),
    );
  }
}
