import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../logic/payment_filter.dart';
import '../../logic/payment_rules.dart';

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

  static String _d(DateTime? d) => d == null
      ? 'Seçilmedi'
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
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(t.toUpperCase(),
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: .6,
              color: p.ink3)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Filtre',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
          _label('Yöntem'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in paymentMethodNames.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: _f.method == e.key,
                onSelected: (on) => setState(
                    () => _f = _f.copyWith(method: () => on ? e.key : null)),
              ),
          ]),
          _label('Durum'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in const [
              ('cleared', 'Kesinleşti'),
              ('cancelled', 'İptal edildi'),
              ('bounced', 'Karşılıksız'),
            ])
              ChoiceChip(
                label: Text(e.$2),
                selected: _f.status == e.$1,
                onSelected: (on) => setState(
                    () => _f = _f.copyWith(status: () => on ? e.$1 : null)),
              ),
          ]),
          _label('Tarih aralığı'),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    key: const ValueKey('filter-from'),
                    onPressed: () => _pick(true),
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text('Başlangıç: ${_d(_f.from)}'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    key: const ValueKey('filter-to'),
                    onPressed: () => _pick(false),
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text('Bitiş: ${_d(_f.to)}'))),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            ActionChip(
                label: const Text('Bugün'),
                onPressed: () {
                  final t = PaymentFilter.today(DateTime.now());
                  setState(() =>
                      _f = _f.copyWith(from: () => t.from, to: () => t.to));
                }),
            ActionChip(
                label: const Text('Son 7 gün'),
                onPressed: () {
                  final n = DateTime.now();
                  final t = DateTime(n.year, n.month, n.day);
                  setState(() => _f = _f.copyWith(
                      from: () => t.subtract(const Duration(days: 6)),
                      to: () => t));
                }),
            ActionChip(
                label: const Text('Bu ay'),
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
                child: const Text('Temizle')),
            const Spacer(),
            FilledButton(
                onPressed: () => Navigator.of(context).pop(_f),
                child: const Text('Uygula')),
          ]),
        ]),
      ),
    );
  }
}
