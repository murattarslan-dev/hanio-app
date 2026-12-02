import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../logic/expense_math.dart' show taxTypeLabels, periodText;
import '../../logic/payment_filter.dart';
import '../../logic/payment_rules.dart';
import '../../../../l10n/l10n.dart';

/// "Filtre" paneli: yontem, tarih araligi, durum. Uygula ile yeni filtreyi,
/// kapatilirsa null doner. Arama (q) ve yon cipleri listede kalir.
Future<PaymentFilter?> showPaymentFilterSheet(
    BuildContext context, PaymentFilter current) {
  return showModalBottomSheet<PaymentFilter>(
    context: context,
    // Kok navigator: kabugun yuzen hub'inin USTUNDE acilsin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _FilterSheet(initial: current),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final PaymentFilter initial;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late PaymentFilter _f = widget.initial;
  late final _categoryC = TextEditingController(text: widget.initial.category);

  @override
  void dispose() {
    _categoryC.dispose();
    super.dispose();
  }

  PaymentFilter get _result {
    final c = _categoryC.text.trim();
    return _f.copyWith(category: () => c.isEmpty ? null : c);
  }

  String _d(DateTime? d) => d == null
      ? context.l10n.paymentsFilterNotSelected
      : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  Future<void> _pick(bool from) async {
    final init = (from ? _f.from : _f.to) ?? DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: init,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d == null) return;
    setState(() =>
        _f = from ? _f.copyWith(from: () => d) : _f.copyWith(to: () => d));
  }

  Widget _label(String t) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(trUpper(t),
          style: context.type.caption.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: .6,
          )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.paymentsFilterTitle, style: context.type.subtitle),
          _label(context.l10n.paymentsFilterKind),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in [
              ('expense', context.l10n.paymentsKindExpense),
              ('payroll', context.l10n.paymentsKindPayroll),
              ('tax', context.l10n.paymentsKindTax),
              ('none', context.l10n.paymentsKindPartnerOther),
            ])
              ChoiceChip(
                key: ValueKey('filter-kind-${e.$1}'),
                label: Text(e.$2),
                selected: _f.expenseKind == e.$1,
                onSelected: (on) => setState(() => _f = _f.copyWith(
                    expenseKind: () => on ? e.$1 : null,
                    // Tur degisince ona bagli alt filtreler temizlenir.
                    employeeId: on && e.$1 == 'payroll' ? null : () => null,
                    employeeName: on && e.$1 == 'payroll' ? null : () => null,
                    taxType: on && e.$1 == 'tax' ? null : () => null,
                    period: on && e.$1 == 'tax' ? null : () => null)),
              ),
          ]),
          if (_f.employeeId != null || _f.taxType != null || _f.period != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                if (_f.employeeId != null)
                  InputChip(
                    label: Text(context.l10n.paymentsFilterEmployee(
                        (_f.employeeName ?? '').isEmpty
                            ? context.l10n.paymentsFilterEmployeeSelected
                            : _f.employeeName!)),
                    onDeleted: () => setState(() => _f = _f.copyWith(
                        employeeId: () => null, employeeName: () => null)),
                  ),
                if (_f.taxType != null)
                  InputChip(
                    label: Text(taxTypeLabels[_f.taxType] ?? _f.taxType!),
                    onDeleted: () =>
                        setState(() => _f = _f.copyWith(taxType: () => null)),
                  ),
                if (_f.period != null)
                  InputChip(
                    label: Text(context.l10n
                        .paymentsFilterPeriod(periodText(_f.period))),
                    onDeleted: () =>
                        setState(() => _f = _f.copyWith(period: () => null)),
                  ),
              ]),
            ),
          _label(context.l10n.paymentsFilterCategory),
          TextField(
            key: const ValueKey('filter-category'),
            controller: _categoryC,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
                isDense: true,
                hintText: context.l10n.paymentsFilterCategoryHint,
                prefixIcon: const Icon(Icons.sell_outlined, size: 18)),
          ),
          _label(context.l10n.paymentsFilterMethod),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in paymentMethodNames.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: _f.method == e.key,
                onSelected: (on) => setState(
                    () => _f = _f.copyWith(method: () => on ? e.key : null)),
              ),
          ]),
          _label(context.l10n.paymentsFilterStatus),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in [
              ('cleared', context.l10n.paymentsStatusCleared),
              ('cancelled', context.l10n.paymentsStatusCancelled),
              ('bounced', context.l10n.paymentsStatusBounced),
            ])
              ChoiceChip(
                label: Text(e.$2),
                selected: _f.status == e.$1,
                onSelected: (on) => setState(
                    () => _f = _f.copyWith(status: () => on ? e.$1 : null)),
              ),
          ]),
          _label(context.l10n.paymentsFilterDateRange),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    key: const ValueKey('filter-from'),
                    onPressed: () => _pick(true),
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(context.l10n.paymentsFilterFrom(_d(_f.from))))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    key: const ValueKey('filter-to'),
                    onPressed: () => _pick(false),
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(context.l10n.paymentsFilterTo(_d(_f.to))))),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            ActionChip(
                label: Text(context.l10n.paymentsRangeToday),
                onPressed: () {
                  final t = PaymentFilter.today(DateTime.now());
                  setState(() =>
                      _f = _f.copyWith(from: () => t.from, to: () => t.to));
                }),
            ActionChip(
                label: Text(context.l10n.paymentsRangeLast7),
                onPressed: () {
                  final n = DateTime.now();
                  final t = DateTime(n.year, n.month, n.day);
                  setState(() => _f = _f.copyWith(
                      from: () => t.subtract(const Duration(days: 6)),
                      to: () => t));
                }),
            ActionChip(
                label: Text(context.l10n.paymentsRangeThisMonth),
                onPressed: () {
                  final n = DateTime.now();
                  setState(() => _f = _f.copyWith(
                      from: () => DateTime(n.year, n.month),
                      to: () => DateTime(n.year, n.month, n.day)));
                }),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            TextButton(
                onPressed: () => Navigator.of(context)
                    .pop(PaymentFilter(q: widget.initial.q)),
                child: Text(context.l10n.paymentsFilterReset)),
            const Spacer(),
            FilledButton(
                key: const ValueKey('filter-apply'),
                onPressed: () => Navigator.of(context).pop(_result),
                child: Text(context.l10n.paymentsFilterApply)),
          ]),
        ]),
      ),
    );
  }
}
