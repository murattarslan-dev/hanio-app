import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../logic/payment_rules.dart';
import '../../../../l10n/l10n.dart';

/// Gun sonu / donem ozeti karti (GET /payments/summary). Tutarlar TRY;
/// iptal ve karsiliksiz kayitlar toplamlara girmez.
class PaymentSummaryCard extends StatelessWidget {
  const PaymentSummaryCard(
      {super.key, required this.summary, required this.title});

  final Map<String, dynamic> summary;
  final String title;

  static double _n(dynamic v) => v is num ? v.toDouble() : 0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = Map<String, dynamic>.from((summary['totals'] as Map?) ?? {});
    final methods = ((summary['by_method'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final cancelled = _n(summary['cancelled_count']).toInt();
    final unalloc = _n(t['unallocated']);

    Widget stat(String label, double v, Color c) => Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.type.caption),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(v, currency: 'TRY'),
                  style: context.type.title.copyWith(color: c)),
            ),
          ]),
        );

    return Container(
      key: const ValueKey('payment-summary'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.summarize_outlined, size: 18, color: p.primaryInk),
          const SizedBox(width: 6),
          Expanded(
            child: Text(title,
                style: context.type.bodySm.copyWith(
                  fontWeight: FontWeight.w800,
                  color: p.onSurface,
                )),
          ),
          Text(context.l10n.paymentsSummaryCount(_n(t['count']).toInt()),
              style: context.type.caption),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          stat(context.l10n.paymentsSummaryIn, _n(t['in']), p.primaryInk),
          stat(context.l10n.paymentsSummaryOut, _n(t['out']), p.danger),
          stat(
              context.l10n.paymentsSummaryNet, _n(summary['net']), p.onSurface),
        ]),
        if (methods.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in methods)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(999)),
                child: Text(
                    '${m['direction'] == 'out' ? '↑' : '↓'} ${paymentMethodNames[m['method']] ?? m['method']}: ${money(m['amount'], currency: 'TRY')}',
                    style: context.type.caption.copyWith(color: p.ink2)),
              ),
          ]),
        ],
        if (cancelled > 0 || unalloc > 0.005) ...[
          const SizedBox(height: 8),
          Text(
              [
                if (unalloc > 0.005)
                  context.l10n.paymentsSummaryUnallocated(
                      money(unalloc, currency: 'TRY')),
                if (cancelled > 0)
                  context.l10n.paymentsSummaryCancelled(cancelled),
              ].join(' · '),
              style: context.type.caption),
        ],
      ]),
    );
  }
}
