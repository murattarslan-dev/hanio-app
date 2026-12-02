import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/payment_repository.dart';
import '../../logic/check_lifecycle.dart';
import '../../logic/supplier_account.dart';
import '../../../../l10n/l10n.dart';
import '../../logic/checks_cubit.dart' show checkDate;

/// Cek/senet aksiyonu icin kullanicidan alinan bilgiler.
typedef CheckActionInput = ({String? accountId, DateTime date, String? note});

/// Aksiyon icin hesaba uygun kasalar: aktif, portfoy ve tedarikciye bagli olmayan.
List<Map<String, dynamic>> checkActionAccounts(
        List<Map<String, dynamic>> all) =>
    withoutSupplierLinked(all)
        .where((a) => a['type'] != 'check_portfolio' && a['is_active'] != false)
        .toList();

/// On secili hesap: tahsilde ise tahsile verildigi hesap; tahsile vermede
/// ilk banka hesabi; yoksa ilk uygun hesap.
String? checkActionDefaultAccount(String action, Map<String, dynamic> check,
    List<Map<String, dynamic>> accounts) {
  final ids = accounts.map((a) => '${a['id']}').toSet();
  final dep = check['deposit_account_id']?.toString();
  if (action == 'collect' && dep != null && ids.contains(dep)) return dep;
  if (action == 'deposit') {
    for (final a in accounts) {
      if (a['type'] == 'bank') return '${a['id']}';
    }
  }
  return accounts.isEmpty ? null : '${accounts.first['id']}';
}

/// Aksiyon onay/bilgi diyalogu. Tahsile verme ve tahsilde hesap + tarih +
/// not; karsiliksiz ve iadede onay metni + not. Vazgecilirse null.
Future<CheckActionInput?> showCheckActionDialog(
  BuildContext context, {
  required String action,
  required Map<String, dynamic> check,
  required PaymentRepository repo,
}) =>
    showDialog<CheckActionInput>(
      context: context,
      builder: (_) =>
          _CheckActionDialog(action: action, check: check, repo: repo),
    );

class _CheckActionDialog extends StatefulWidget {
  const _CheckActionDialog(
      {required this.action, required this.check, required this.repo});
  final String action;
  final Map<String, dynamic> check;
  final PaymentRepository repo;

  @override
  State<_CheckActionDialog> createState() => _CheckActionDialogState();
}

class _CheckActionDialogState extends State<_CheckActionDialog> {
  final _note = TextEditingController();
  List<Map<String, dynamic>> _accounts = const [];
  String? _accountId;
  DateTime _date = DateTime.now();
  bool _loading = false;
  String? _error;

  bool get _needsAccount => checkActionNeedsAccount(widget.action);

  @override
  void initState() {
    super.initState();
    if (_needsAccount) _loadAccounts();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadAccounts() async {
    setState(() => _loading = true);
    try {
      final all = checkActionAccounts(await widget.repo.cashAccounts());
      if (!mounted) return;
      setState(() {
        _accounts = all;
        _accountId =
            checkActionDefaultAccount(widget.action, widget.check, all);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = d);
  }

  void _submit() {
    if (_needsAccount && _accountId == null) {
      setState(() => _error = context.l10n.paymentsCheckActionPickAccount);
      return;
    }
    Navigator.pop<CheckActionInput>(context, (
      accountId: _needsAccount ? _accountId : null,
      date: _date,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final action = widget.action;
    final danger = action == 'bounce';
    return AlertDialog(
      title: Text(checkActionLabels[action] ?? action),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    checkActionConfirm(action,
                        endorsed: widget.check['status'] == 'endorsed'),
                    style: context.type.bodySm),
                const SizedBox(height: 14),
                if (_needsAccount) ...[
                  if (_loading)
                    const LinearProgressIndicator()
                  else if (_accounts.isEmpty)
                    Text(context.l10n.paymentsCheckActionNoAccount,
                        style: context.type.bodySm.copyWith(color: p.danger))
                  else
                    DropdownButtonFormField<String>(
                      key: const ValueKey('check-action-account'),
                      initialValue: _accountId,
                      isExpanded: true,
                      decoration: InputDecoration(
                          labelText: action == 'deposit'
                              ? context.l10n.paymentsCheckActionDepositBank
                              : context.l10n.paymentsCheckActionTargetAccount),
                      items: [
                        for (final a in _accounts)
                          DropdownMenuItem(
                              value: '${a['id']}',
                              child: Text('${a['name'] ?? ''}',
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _accountId = v),
                    ),
                  const SizedBox(height: 12),
                ],
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: InputDecoration(
                        labelText: context.l10n.paymentsDateLabel,
                        isDense: true),
                    child: Row(children: [
                      Expanded(child: Text(checkDate(_date.toIso8601String()))),
                      Icon(Icons.event_outlined, size: 18, color: p.ink3),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _note,
                  maxLines: 2,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                      labelText: context.l10n.paymentsNoteOptionalLabel),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(color: p.danger)),
                ],
              ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonCancelForm)),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(
                  backgroundColor: p.danger, foregroundColor: p.onPrimary)
              : null,
          onPressed: _loading ? null : _submit,
          child: Text(checkActionLabels[action] ??
              context.l10n.paymentsConfirmFallback),
        ),
      ],
    );
  }
}
