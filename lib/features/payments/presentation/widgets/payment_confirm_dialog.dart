import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/utils/format.dart';
import '../../data/payment_repository.dart';

/// Taslak (otomatik KDV) odemeyi onaylama: kasa/hesap, yontem, tarih, tutar ve
/// referans. Vazgecilirse null; onaylanirsa POST /payments/:id/confirm govdesi.
Future<Map<String, dynamic>?> showPaymentConfirmDialog(BuildContext context,
        {required PaymentRepository repo, required double amount}) =>
    showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ConfirmDialog(repo: repo, amount: amount),
    );

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.repo, required this.amount});
  final PaymentRepository repo;
  final double amount;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  List<Map<String, dynamic>> _accounts = const [];
  bool _loading = true;
  String? _error;
  String? _accountId;
  String _method = 'eft';
  DateTime _date = DateTime.now();
  late final _amountC = TextEditingController(
      // Kurus her zaman iki hane: 325.592,80 (325.592,8 degil).
      text: money(widget.amount));
  final _refC = TextEditingController();

  static const _methods = {
    'eft': 'Havale/EFT',
    'cash': 'Nakit',
    'credit_card': 'Kart',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountC.dispose();
    _refC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await widget.repo.cashAccounts();
      if (!mounted) return;
      setState(() {
        _accounts = list
            .where((a) =>
                a['type'] != 'check_portfolio' && a['is_active'] != false)
            .toList();
        // Vergi genelde bankadan: once banka hesabi.
        final bank = _accounts.where((a) => a['type'] == 'bank');
        final first = bank.isNotEmpty
            ? bank.first
            : (_accounts.isNotEmpty ? _accounts.first : null);
        _accountId = first == null ? null : '${first['id']}';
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

  double get _amount => double.tryParse(unformatInput(_amountC.text)) ?? 0;

  void _submit() {
    if (_accountId == null) {
      setState(() => _error = 'Kasa/hesap seçin');
      return;
    }
    if (_amount <= 0) {
      setState(() => _error = 'Tutar girin');
      return;
    }
    final d = _date;
    Navigator.pop(context, {
      'target_account_id': _accountId,
      'method': _method,
      'amount': _amount,
      'received_at':
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      if (_refC.text.trim().isNotEmpty) 'reference_no': _refC.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ödemeyi onayla'),
      content: SizedBox(
        width: 380,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(
                    key: const ValueKey('confirm-account'),
                    initialValue: _accountId,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Ödendiği hesap'),
                    items: [
                      for (final a in _accounts)
                        DropdownMenuItem(
                            value: '${a['id']}',
                            child: Text('${a['name'] ?? ''}',
                                maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _accountId = v),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in _methods.entries)
                      ChoiceChip(
                          label: Text(e.value),
                          selected: _method == e.key,
                          onSelected: (_) => setState(() => _method = e.key)),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('confirm-amount'),
                    controller: _amountC,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [ThousandsInputFormatter()],
                    decoration: const InputDecoration(
                        labelText: 'Ödenen tutar',
                        suffixText: 'TRY',
                        helperText:
                            'Eksik öderseniz kalan için yeni taslak açılır'),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ödeme tarihi'),
                    subtitle: Text(
                        '${_date.day.toString().padLeft(2, '0')}.${_date.month.toString().padLeft(2, '0')}.${_date.year}'),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final d = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100));
                      if (d != null) setState(() => _date = d);
                    },
                  ),
                  TextField(
                    controller: _refC,
                    decoration: const InputDecoration(
                        labelText: 'Referans / tahakkuk no (isteğe bağlı)'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                ]),
              ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç')),
        FilledButton(
            key: const ValueKey('confirm-submit'),
            onPressed: _loading ? null : _submit,
            child: const Text('Onayla')),
      ],
    );
  }
}
