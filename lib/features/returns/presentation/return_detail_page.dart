import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../orders/orders_module.dart';
import '../../partners/partners_module.dart';
import '../data/return_repository.dart';
import '../logic/return_detail_cubit.dart';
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
                      Text('${r['code'] ?? ''}',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: p.onSurface)),
                      const SizedBox(height: 2),
                      Text(
                        [s.customerName, dayText(r['return_date'])]
                            .where((e) => e.isNotEmpty)
                            .join(' · '),
                        style: TextStyle(fontSize: 12.5, color: p.ink3),
                      ),
                    ]),
              ),
              cancelled
                  ? const HanioChip('İptal edildi', tone: HanioTone.danger)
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
                'Bu kayıt ${dayText(r['cancelled_at'])} tarihinde iptal edildi. '
                'Stok, cari, sipariş ve kasa etkileri ters kayıtla geri alındı.'
                '${'${r['cancel_reason'] ?? ''}'.isNotEmpty ? ' Neden: ${r['cancel_reason']}' : ''}',
                style: TextStyle(
                    fontSize: 12.5,
                    color: p.danger,
                    fontWeight: FontWeight.w700),
              ),
            ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (s.customerName.isNotEmpty)
              HanioButton(purchase ? 'Tedarikçi' : 'Müşteri',
                  icon: Icons.person_outline,
                  tone: HanioTone.neutral,
                  onPressed: () =>
                      context.goPartnerDetail('${r['customer_id']}')),
            if (orderId != null)
              HanioButton('Sipariş',
                  icon: Icons.receipt_long_outlined,
                  tone: HanioTone.neutral,
                  onPressed: () => context.goOrderDetail(orderId)),
          ]),
          if (ins.isNotEmpty)
            HanioSectionCard(
              label: kind == 'exchange'
                  ? 'Müşteriden alınan'
                  : (purchase
                      ? 'Tedarikçiye iade edilen'
                      : 'İade edilen ürünler'),
              child: Column(
                  children: [for (final it in ins) _line(context, it, cur)]),
            ),
          if (outs.isNotEmpty)
            HanioSectionCard(
              label: 'Müşteriye verilen',
              child: Column(
                  children: [for (final it in outs) _line(context, it, cur)]),
            ),
          HanioSectionCard(
            label: 'Tutarlar',
            child: Column(children: [
              summaryRow(
                  context,
                  kind == 'exchange' ? 'Alınan ürünler' : 'İade tutarı',
                  money(r['returned_total'], currency: cur)),
              if (kind == 'exchange')
                summaryRow(context, 'Verilen ürünler',
                    money(r['given_total'], currency: cur)),
              summaryRow(
                context,
                purchase
                    ? 'Tedarikçiden alacak'
                    : (net > 0 ? 'Müşteri öder' : 'Müşteriye iade'),
                money(net.abs(), currency: cur),
                strong: true,
                color: toUs ? p.accentInk : p.primaryInk,
              ),
              const Divider(),
              if (credit > 0)
                summaryRow(
                    context,
                    purchase
                        ? 'Sipariş borcumuzdan düşülen'
                        : 'Siparişin borcundan düşülen',
                    money(credit, currency: cur)),
              if (settle > 0)
                summaryRow(
                    context,
                    toUs ? 'Kasaya tahsil edilen' : 'Kasadan iade edilen',
                    money(settle, currency: cur)),
              if (carryOver > 0.005)
                summaryRow(
                    context,
                    purchase
                        ? 'Carida alacağımız kalan'
                        : (net > 0
                            ? 'Cariye borç yazılan'
                            : 'Carida alacak kalan'),
                    money(carryOver, currency: cur)),
              if (s.warehouseName.isNotEmpty)
                summaryRow(context, 'Depo', s.warehouseName),
            ]),
          ),
          if ((r['reason'] ?? '').toString().isNotEmpty ||
              (r['note'] ?? '').toString().isNotEmpty)
            HanioSectionCard(
              label: 'Not',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((r['reason'] ?? '').toString().isNotEmpty)
                      Text('Neden: ${r['reason']}',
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
              label: Text(s.busy ? 'İptal ediliyor…' : 'Bu kaydı iptal et'),
            ),
        ]),
      ),
    );
  }

  Future<void> _cancel(BuildContext context) async {
    var reason = '';
    final ok = await confirmAction(
      context,
      title: 'Kayıt iptal edilsin mi?',
      confirmLabel: 'İptal et',
      content: _CancelReason(onChanged: (v) => reason = v.trim()),
    );
    if (!ok || !context.mounted) return;
    final err = await context.read<ReturnDetailCubit>().cancel(reason);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(err ?? 'Kayıt iptal edildi')));
  }

  Widget _line(BuildContext context, Map<String, dynamic> it, String cur) {
    final p = context.palette;
    final serials = [
      for (final s in (it['serials'] as List? ?? const []))
        (s['serial_no'] ?? (s['lot_no'] != null ? 'Lot ${s['lot_no']}' : ''))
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
            Text('${it['name_snapshot'] ?? 'Ürün'}',
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
            Text(
              '${qty(it['quantity'])} × ${money(it['unit_price'], currency: cur)} + %${qty(it['tax_rate'])} KDV',
              style: TextStyle(fontSize: 12, color: p.ink3),
            ),
            if (serials.isNotEmpty)
              Text(serials.join(', '),
                  style: TextStyle(fontSize: 12, color: p.ink2)),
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
              Text(
                  'Stok, cari, sipariş borcu ve kasa hareketleri ters kayıtla geri alınır. Bu işlem geri alınamaz.',
                  style: TextStyle(color: p.ink2, height: 1.4)),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('cancel-reason'),
                controller: _c,
                onChanged: widget.onChanged,
                decoration: const InputDecoration(
                    hintText: 'İptal nedeni (isteğe bağlı)', isDense: true),
              ),
            ]),
      ),
    );
  }
}
