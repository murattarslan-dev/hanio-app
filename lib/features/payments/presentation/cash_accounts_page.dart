import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';

const _accountTypeLabels = {
  'cash': 'Nakit kasa',
  'bank': 'Banka',
  'credit_card': 'Kredi Karti',
  'check_portfolio': 'Cek portfoyu',
};

class CashAccountsPage extends StatefulWidget {
  const CashAccountsPage({super.key});

  @override
  State<CashAccountsPage> createState() => _CashAccountsPageState();
}

class _CashAccountsPageState extends State<CashAccountsPage> {
  final _repo = PaymentRepository();
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _repo.cashAccounts();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _openCreate() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => _AccountForm(repo: _repo));
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasalar'),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/payments')),
      ),
      floatingActionButton: FloatingActionButton(onPressed: _openCreate, child: const Icon(Icons.add)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _items.isEmpty
                  ? Center(child: Text('Kasa yok', style: TextStyle(color: scheme.outline)))
                  : ListView.separated(
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final a = _items[i];
                        final type = (a['type'] ?? '').toString();
                        return ListTile(
                          leading: CircleAvatar(
                            child: Icon(switch (type) {
                              'bank' => Icons.account_balance_outlined,
                              'credit_card' => Icons.credit_card_outlined,
                              'check_portfolio' => Icons.receipt_outlined,
                              _ => Icons.payments_outlined,
                            }),
                          ),
                          title: Text((a['name'] ?? '').toString()),
                          subtitle: Text([
                            _accountTypeLabels[type] ?? type,
                            if (a['is_liquid'] == true) 'Likit',
                          ].join('  ·  ')),
                          trailing: Text(money(a['balance'], currency: (a['currency'] ?? '').toString()),
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        );
                      },
                    ),
    );
  }
}

class _AccountForm extends StatefulWidget {
  const _AccountForm({required this.repo});
  final PaymentRepository repo;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _name = TextEditingController();
  String _type = 'cash';
  String _currency = 'TRY';
  bool _liquid = true;
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ad gir')));
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.repo.createCashAccount({
        'name': _name.text.trim(),
        'type': _type,
        'currency': _currency,
        'is_liquid': _liquid,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni kasa'),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Ad')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Tip'),
                items: [
                  for (final e in _accountTypeLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'cash'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _currency,
                decoration: const InputDecoration(labelText: 'Doviz'),
                items: const [
                  DropdownMenuItem(value: 'TRY', child: Text('TRY')),
                  DropdownMenuItem(value: 'USD', child: Text('USD')),
                  DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                ],
                onChanged: (v) => setState(() => _currency = v ?? 'TRY'),
              ),
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Likit (harcanabilir)'),
            value: _liquid,
            onChanged: (v) => setState(() => _liquid = v),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context), child: const Text('Iptal')),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}
