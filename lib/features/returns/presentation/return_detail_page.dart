import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../activity/activity_module.dart';
import '../../orders/orders_module.dart';
import '../../partners/partners_module.dart';
import '../returns_module.dart';
import '../data/return_repository.dart';
import '../logic/return_detail_cubit.dart';
import '../../../l10n/l10n.dart';
import '../logic/return_math.dart' show returnLabel, round2;
import 'widgets/return_form_parts.dart' show summaryRow;

/// Iade/degisim detayi: alinan/verilen kalemler, seri/lot, cari ve kasa etkisi.
class ReturnDetailPage extends StatelessWidget {
  const ReturnDetailPage({super.key, required this.id, this.repository});
  final String id;
  final ReturnRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ReturnDetailCubit(repository ?? ReturnRepository(), id)..load(),
      child: Scaffold(
        body: BlocBuilder<ReturnDetailCubit, ReturnDetailState>(
            builder: (context, s) {
          if (s.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.item == null) {
            return HanioError(
                message: s.error,
                onRetry: context.read<ReturnDetailCubit>().load);
          }
          final code = '${s.item!['code'] ?? ''}';
          return ShellTitle(
            title: code.isEmpty ? null : code,
            child: RefreshIndicator(
              onRefresh: () async {
                final err = await context.read<ReturnDetailCubit>().refresh();
                if (err != null && context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(err)));
                }
              },
              child: _content(context, s),
            ),
          );
        }),
      ),
    );
  }

  Widget _content(BuildContext context, ReturnDetailState s) {
    final p = context.palette;
    final r = s.item!;
    final kind = (r['kind'] ?? '').toString();
    final cur = (r['currency'] ?? '').toString();
    final items = [
      for (final e in (r['items'] as List? ?? const []))
        Map<String, dynamic>.from(e as Map)
    ];
    final ins = items.where((e) => e['direction'] != 'out').toList();
    final outs = items.where((e) => e['direction'] == 'out').toList();
    final net = (r['net_amount'] as num?)?.toDouble() ?? 0;
    final credit = (r['order_credit'] as num?)?.toDouble() ?? 0;
    final settle = (r['settle_amount'] as num?)?.toDouble() ?? 0;
    final carryOver = round2(net.abs() - credit - settle);
    final orderId = r['order_id']?.toString();
    final purchase = r['direction'] == 'purchase';
    final cancelled = r['status'] == 'cancelled';
    // Satista net < 0 musteriye iade; alista net < 0 tedarikciden alacak.
    final toUs = purchase ? net < 0 : net > 0;
    final l = context.l10n;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: HanioBody(children: [
          HanioCard(
            child: Row(children: [
              HanioAvatar('',
                  icon: kind == 'exchange'
                      ? Icons.swap_horiz
                      : (purchase
                          ? Icons.north_east
                          : Icons.assignment_return_outlined),
                  size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${r['code'] ?? ''}', style: context.type.subtitle),
                      const SizedBox(height: 2),
                      Text(
                        [s.customerName, dayText(r['return_date'])]
                            .where((e) => e.isNotEmpty)
                            .join(' · '),
                        style: context.type.label.copyWith(
                            fontWeight: FontWeight.w400, color: p.ink3),
                      ),
                    ]),
              ),
              cancelled
                  ? HanioChip(l.returnsStatusCancelled, tone: HanioTone.danger)
                  : HanioChip(returnLabel(r),
                      tone: kind == 'exchange'
                          ? HanioTone.amber
                          : (purchase ? HanioTone.neutral : HanioTone.teal)),
            ]),
          ),
          if (cancelled)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
              child: Text(
                l.returnsCancelledNote(dayText(r['cancelled_at'])) +
                    ('${r['cancel_reason'] ?? ''}'.isNotEmpty
                        ? l.returnsCancelReasonSuffix('${r['cancel_reason']}')
                        : ''),
                style: context.type.label.copyWith(color: p.danger),
              ),
            ),
          // Owner: islem gecmisi akisiyla yeniden aktif et / kalici sil.
          if (cancelled)
            LifecycleActionsCard(
              key: const ValueKey('return-lifecycle'),
              module: 'return',
              id: '${r['id']}',
              status: '${r['status']}',
              label: '${r['code'] ?? ''}',
              onChanged: () =>
                  context.read<ReturnDetailCubit>().load(silent: true),
              onDeleted: () => context.goReturns(),
            ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (s.customerName.isNotEmpty)
              HanioButton(purchase ? l.returnsSupplier : l.returnsCustomer,
                  icon: Icons.person_outline,
                  tone: HanioTone.neutral,
                  onPressed: () =>
                      context.goPartnerDetail('${r['customer_id']}')),
            if (orderId != null)
              HanioButton(l.returnsOrderButton,
                  icon: Icons.receipt_long_outlined,
                  tone: HanioTone.neutral,
                  onPressed: () => context.goOrderDetail(orderId)),
          ]),
          if (ins.isNotEmpty)
            HanioSectionCard(
              label: kind == 'exchange'
                  ? l.returnsSectionTakenFromCustomer
                  : (purchase
                      ? l.returnsSectionReturnedToSupplier
                      : l.returnsSectionReturnedProducts),
              child: Column(
                  children: [for (final it in ins) _line(context, it, cur)]),
            ),
          if (outs.isNotEmpty)
            HanioSectionCard(
              label: l.returnsSectionGivenToCustomer,
              child: Column(
                  children: [for (final it in outs) _line(context, it, cur)]),
            ),
          HanioSectionCard(
            label: l.returnsSectionAmounts,
            child: Column(children: [
              summaryRow(
                  context,
                  kind == 'exchange'
                      ? l.returnsTakenProducts
                      : l.returnsReturnAmount,
                  money(r['returned_total'], currency: cur)),
              if (kind == 'exchange')
                summaryRow(context, l.returnsGivenProducts,
                    money(r['given_total'], currency: cur)),
              summaryRow(
                context,
                purchase
                    ? l.returnsReceivableFromSupplier
                    : (net > 0
                        ? l.returnsCustomerPays
                        : l.returnsRefundToCustomer),
                money(net.abs(), currency: cur),
                strong: true,
                color: toUs ? p.accentInk : p.primaryInk,
              ),
              const Divider(),
              if (credit > 0)
                summaryRow(
                    context,
                    purchase
                        ? l.returnsDeductedFromOurOrderDebt
                        : l.returnsDeductedFromOrderDebt,
                    money(credit, currency: cur)),
              if (settle > 0)
                summaryRow(
                    context,
                    toUs ? l.returnsCollectedToCash : l.returnsRefundedFromCash,
                    money(settle, currency: cur)),
              if (carryOver > 0.005)
                summaryRow(
                    context,
                    purchase
                        ? l.returnsOurReceivableLeft
                        : (net > 0
                            ? l.returnsDebitedToAccount
                            : l.returnsCreditLeft),
                    money(carryOver, currency: cur)),
              if (s.warehouseName.isNotEmpty)
                summaryRow(context, l.returnsWarehouse, s.warehouseName),
            ]),
          ),
          if ((r['reason'] ?? '').toString().isNotEmpty ||
              (r['note'] ?? '').toString().isNotEmpty)
            HanioSectionCard(
              label: l.returnsNoteSection,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((r['reason'] ?? '').toString().isNotEmpty)
                      Text(l.returnsReasonLine('${r['reason']}'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: p.onSurface)),
                    if ((r['note'] ?? '').toString().isNotEmpty)
                      Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('${r['note']}',
                              style: TextStyle(color: p.ink2))),
                  ]),
            ),
          if (!cancelled)
            OutlinedButton.icon(
              key: const ValueKey('cancel-return'),
              onPressed: s.busy ? null : () => _cancel(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: p.danger,
                side: BorderSide(color: p.danger),
                minimumSize: const Size.fromHeight(46),
              ),
              icon: s.busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.undo, size: 18),
              label: Text(s.busy ? l.returnsCancelling : l.returnsCancelThis),
            ),
        ]),
      ),
    );
  }

  Future<void> _cancel(BuildContext context) async {
    var reason = '';
    final ok = await confirmAction(
      context,
      title: context.l10n.returnsCancelTitle,
      confirmLabel: context.l10n.returnsCancelConfirm,
      content: _CancelReason(onChanged: (v) => reason = v.trim()),
    );
    if (!ok || !context.mounted) return;
    final err = await context.read<ReturnDetailCubit>().cancel(reason);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? context.l10n.returnsCancelled)));
  }

  Widget _line(BuildContext context, Map<String, dynamic> it, String cur) {
    final p = context.palette;
    final l = context.l10n;
    final serials = [
      for (final s in (it['serials'] as List? ?? const []))
        (s['serial_no'] ??
                (s['lot_no'] != null
                    ? l.returnsLotLabel('${s['lot_no']}')
                    : ''))
            .toString(),
    ].where((e) => e.isNotEmpty).toList();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration:
          BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${it['name_snapshot'] ?? l.returnsProductFallback}',
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
            Text(
              l.returnsLinePriceVat(qty(it['quantity']),
                  money(it['unit_price'], currency: cur), qty(it['tax_rate'])),
              style: context.type.caption,
            ),
            if (serials.isNotEmpty)
              Text(serials.join(', '),
                  style: context.type.caption.copyWith(color: p.ink2)),
          ]),
        ),
        Text(money(it['line_total'], currency: cur),
            style: TextStyle(fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
    );
  }
}

/// Iptal onayinin icerigi: sonuc metni + istege bagli neden alani.
class _CancelReason extends StatefulWidget {
  const _CancelReason({required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  State<_CancelReason> createState() => _CancelReasonState();
}

class _CancelReasonState extends State<_CancelReason> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.returnsCancelMessage,
                  style: TextStyle(color: p.ink2, height: 1.4)),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('cancel-reason'),
                controller: _c,
                onChanged: widget.onChanged,
                decoration: InputDecoration(
                    hintText: context.l10n.returnsCancelReasonHint,
                    isDense: true),
              ),
            ]),
      ),
    );
  }
}
