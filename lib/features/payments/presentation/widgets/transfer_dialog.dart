import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/payment_repository.dart';
import '../../logic/cash_account_cubit.dart';
import '../../logic/supplier_account.dart';
import '../../logic/transfer_math.dart';
import '../../../../l10n/l10n.dart';

/// Kaynak hesaptan (kredi karti / vadeli) baska hesaba aktarim.
///
/// Girilen tutar kaynaktan cikan BRUT tutardir. Komisyon oran (%) ya da
/// gercek kesinti tutari olarak girilir; hedefe net tutar gecer, kesinti
/// kaynak hesapta "komisyon" gideri olarak kalir. Basariliysa true doner.
///
/// [handover]: temsilci kasasini merkeze teslim: hedef yalniz temsilci
/// kasasi olmayan vadesiz kasa/banka, komisyon 0 ve komisyon alani gizli.
Future<bool?> showTransferDialog(
  BuildContext context, {
  required PaymentRepository repo,
  required Map<String, dynamic> source,
  double? amount,
  bool handover = false,
  double? commissionRate,
}) =>
    showDialog<bool>(
        context: context,
        builder: (_) => _TransferDialog(
            repo: repo,
            source: source,
            initialAmount: amount,
            initialRate: commissionRate,
            handover: handover));

/// Teslim hedefi olabilir mi: aktif, temsilci kasasi degil, kasa ya da banka.
bool isHandoverTarget(Map<String, dynamic> a, Map<String, dynamic> source) =>
    '${a['id']}' != '${source['id']}' &&
    a['is_active'] != false &&
    (a['owner_user_id'] == null || '${a['owner_user_id']}'.isEmpty) &&
    (a['type'] == 'cash' || a['type'] == 'bank') &&
    (a['currency'] ?? 'TRY') == (source['currency'] ?? 'TRY');

class _TransferDialog extends StatefulWidget {
  const _TransferDialog(
      {required this.repo,
      required this.source,
      this.initialAmount,
      this.initialRate,
      this.handover = false});
  final PaymentRepository repo;
  final Map<String, dynamic> source;

  /// Baslangic tutari (orn. vadesi dolan tahsilatin kalani); yoksa tum bakiye.
  final double? initialAmount;

  /// Baslangic komisyon orani (kart taksitli tahsilatin orani); yoksa hesabin.
  final double? initialRate;
  final bool handover;

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

enum _ComMode { rate, amount }

class _TransferDialogState extends State<_TransferDialog> {
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _comAmount = TextEditingController();
  final _note = TextEditingController();

  List<Map<String, dynamic>> _targets = const [];
  String? _targetId;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  /// Kayit hatasi: diyalog icinde (SnackBar diyalogun arkasinda kalir).
  String? _submitError;
  _ComMode _mode = _ComMode.rate;
  DateTime _date = DateTime.now();

  Map<String, dynamic> get _src => widget.source;
  String get _currency => (_src['currency'] ?? 'TRY').toString();
  double get _balance => parseNum(_src['balance']) ?? 0;

  @override
  void initState() {
    super.initState();
    _amount.text = money(widget.initialAmount ?? _balance);
    _rate.text = widget.handover
        ? '0'
        : rateText(
            widget.initialRate ?? parseNum(_src['commission_rate']) ?? 0);
    _loadTargets();
  }

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    _comAmount.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Hedef sirasi: vadesiz banka, vadesiz diger (kasa), vadeli hesaplar.
  static int _targetRank(Map<String, dynamic> a) =>
      a['is_liquid'] == true ? (a['type'] == 'bank' ? 0 : 1) : 2;

  Future<void> _loadTargets() async {
    if (_error != null) {
      setState(() {
        _error = null;
        _loading = true;
      });
    }
    try {
      final all = await widget.repo.cashAccounts();
      // Ayni para birimindeki diger aktif hesaplar; likit (vadesiz) olanlar once.
      final targets = withoutSupplierLinked(all)
          .where((a) => widget.handover
              ? isHandoverTarget(a, _src)
              : '${a['id']}' != '${_src['id']}' &&
                  a['is_active'] != false &&
                  a['type'] != 'check_portfolio' &&
                  (a['currency'] ?? 'TRY') == _currency)
          .toList()
        ..sort((a, b) => _targetRank(a) - _targetRank(b));
      if (!mounted) return;
      setState(() {
        _targets = targets;
        _targetId = targets.isEmpty ? null : '${targets.first['id']}';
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

  /// Binlik ayracli tutar alani ("5.000,50") -> 5000.5.
  double _moneyOf(TextEditingController c) =>
      double.tryParse(unformatInput(c.text)) ?? 0;

  TransferSplit get _split {
    final gross = _moneyOf(_amount);
    if (_mode == _ComMode.amount) {
      return splitTransfer(gross, commission: _moneyOf(_comAmount));
    }
    return splitTransfer(gross, rate: parseNum(_rate.text) ?? 0);
  }

  String? get _invalidReason {
    final s = _split;
    if (_targetId == null) return context.l10n.paymentsTransferNoTarget;
    if (s.gross <= 0) return context.l10n.paymentsErrorAmountRequired;
    if (s.gross > _balance + 0.005) {
      return context.l10n.paymentsTransferOverBalance;
    }
    if (!s.isValid) return context.l10n.paymentsTransferBadCommission;
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(2000),
        lastDate: now);
    if (d != null) setState(() => _date = d);
  }

  Future<void> _submit() async {
    final reason = _invalidReason;
    if (reason != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(reason)));
      return;
    }
    final s = _split;
    setState(() => _submitting = true);
    try {
      final d = _date;
      await widget.repo.createTransfer({
        'from_account_id': '${_src['id']}',
        'to_account_id': _targetId,
        'amount': s.gross,
        if (_mode == _ComMode.rate)
          'commission_rate': parseNum(_rate.text) ?? 0,
        if (_mode == _ComMode.amount) 'commission_amount': s.commission,
        'value_date':
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
        if (_note.text.trim().isNotEmpty)
          'description': _note.text.trim()
        else if (widget.handover)
          'description': 'Kasaya teslim',
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = apiErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Text(widget.handover
          ? context.l10n.paymentsHandoverTitle
          : context.l10n.paymentsTransferTitle),
      content: SizedBox(
        width: 400,
        child: _loading
            ? const SizedBox(
                height: 120, child: Center(child: CircularProgressIndicator()))
            : _error != null
                ? HanioError(message: _error, onRetry: _loadTargets)
                : _targets.isEmpty
                    ? Text(widget.handover
                        ? context.l10n.paymentsHandoverNoTarget
                        : context.l10n.paymentsTransferNoTargetLong(_currency))
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(child: _form(p)),
                        if (_submitError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(_submitError!,
                                style: context.type.bodySm
                                    .copyWith(color: p.danger)),
                          ),
                      ]),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: Text(context.l10n.commonCancelForm)),
        if (!_loading && _targets.isNotEmpty)
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(widget.handover
                    ? context.l10n.paymentsHandoverButton
                    : context.l10n.paymentsTransferButton),
          ),
      ],
    );
  }

  Widget _form(AppPalette p) {
    final s = _split;
    final reason = _invalidReason;
    final d = _date;
    return SingleChildScrollView(
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
                context.l10n.paymentsTransferSourceLine('${_src['name'] ?? ''}',
                    money(_balance, currency: _currency)),
                style: context.type.label.copyWith(
                  color: p.ink3,
                  fontWeight: FontWeight.w600,
                )),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _targetId,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: widget.handover
                      ? context.l10n.paymentsHandoverTarget
                      : context.l10n.paymentsTransferTarget),
              items: [
                for (final a in _targets)
                  DropdownMenuItem(
                    value: '${a['id']}',
                    child: Text(
                      '${a['name'] ?? ''} · ${accountTypeLabels[a['type']] ?? a['type']}'
                      '${a['is_liquid'] == true ? '' : context.l10n.paymentsTermDepositSuffix}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _targetId = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [ThousandsInputFormatter()],
              decoration: InputDecoration(
                labelText: context.l10n.paymentsAmountLabel,
                suffixText: _currency,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (!widget.handover) ...[
              const SizedBox(height: 14),
              SegmentedButton<_ComMode>(
                segments: [
                  ButtonSegment(
                      value: _ComMode.rate,
                      label: Text(context.l10n.paymentsTransferModeRate)),
                  ButtonSegment(
                      value: _ComMode.amount,
                      label: Text(context.l10n.paymentsTransferModeAmount)),
                ],
                selected: {_mode},
                onSelectionChanged: (v) => setState(() => _mode = v.first),
              ),
              const SizedBox(height: 10),
              if (_mode == _ComMode.rate)
                TextField(
                  controller: _rate,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: context.l10n.paymentsCommissionRate,
                      suffixText: '%'),
                  onChanged: (_) => setState(() {}),
                )
              else
                TextField(
                  controller: _comAmount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [ThousandsInputFormatter()],
                  decoration: InputDecoration(
                    labelText: context.l10n.paymentsTransferCommissionCut,
                    suffixText: _currency,
                    helperText: context.l10n.paymentsTransferCommissionHelper,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
            ],
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: InputDecoration(
                    labelText: context.l10n.paymentsDateLabel,
                    suffixIcon: const Icon(Icons.event_outlined)),
                child: Text(
                    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
                controller: _note,
                decoration: InputDecoration(
                    labelText: context.l10n.paymentsDescriptionOptional)),
            const SizedBox(height: 16),
            if (widget.handover)
              Text(
                  reason ??
                      context.l10n.paymentsHandoverPreview(
                          money(s.net, currency: _currency)),
                  style: context.type.bodySm.copyWith(
                    fontWeight: FontWeight.w700,
                    color: reason == null ? p.primaryInk : p.danger,
                  ))
            else
              _preview(p, s, reason),
          ]),
    );
  }

  /// Brut -> komisyon -> net ozeti.
  Widget _preview(AppPalette p, TransferSplit s, String? reason) {
    Widget row(String label, String value, {Color? color, bool bold = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(label, style: context.type.bodySm)),
            const SizedBox(width: 8),
            // Uzun tutar dar diyalogda tasmasin: kuculur.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(value,
                    style: (bold ? context.type.title : context.type.bodySm)
                        .copyWith(
                            fontWeight:
                                bold ? FontWeight.w800 : FontWeight.w700,
                            color: color ?? p.onSurface)),
              ),
            ),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line),
      ),
      child: Column(children: [
        row(context.l10n.paymentsTransferGross,
            money(s.gross, currency: _currency)),
        row(
            context.l10n.paymentsTransferCommission(
                rateText((s.rate * 100).round() / 100)),
            '− ${money(s.commission, currency: _currency)}',
            color: p.danger),
        Divider(height: 14, color: p.line),
        row(context.l10n.paymentsTransferNet, money(s.net, currency: _currency),
            bold: true, color: p.primaryInk),
        if (reason != null) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(reason,
                style: context.type.caption.copyWith(
                  color: p.danger,
                  fontWeight: FontWeight.w700,
                )),
          ),
        ],
      ]),
    );
  }
}
