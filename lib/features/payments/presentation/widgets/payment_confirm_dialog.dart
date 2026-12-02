import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/utils/format.dart';
import '../../data/payment_repository.dart';
import '../../logic/supplier_account.dart';
import '../../../../l10n/l10n.dart';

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

  static Map<String, String> _methods(AppLocalizations l) => {
        'eft': l.paymentsMethodEft,
        'cash': l.paymentsMethodCash,
        'credit_card': l.paymentsMethodCard,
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
        _accounts = withoutSupplierLinked(list)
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
      setState(() => _error = context.l10n.paymentsErrorPickAccount);
      return;
    }
    if (_amount <= 0) {
      setState(() => _error = context.l10n.paymentsErrorAmountRequired);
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
      title: Text(context.l10n.paymentsConfirmTitle),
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
                    decoration: InputDecoration(
                        labelText: context.l10n.paymentsConfirmAccount),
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
                    for (final e in _methods(context.l10n).entries)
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
                    decoration: InputDecoration(
                        labelText: context.l10n.paymentsConfirmAmount,
                        suffixText: 'TRY',
                        helperText: context.l10n.paymentsConfirmAmountHelper),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.l10n.paymentsConfirmDate),
                    subtitle: Text(dayText(_date)),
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
                    decoration: InputDecoration(
                        labelText: context.l10n.paymentsConfirmReference),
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
            child: Text(context.l10n.commonCancelForm)),
        FilledButton(
            key: const ValueKey('confirm-submit'),
            onPressed: _loading ? null : _submit,
            child: Text(context.l10n.paymentsConfirmButton)),
      ],
    );
  }
}
