import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../partners/partners_module.dart';
import '../../warehouses/warehouses_module.dart';
import '../data/stock_repository.dart';
import '../logic/stock_cubits.dart';
import '../logic/stock_lots.dart';
import 'widgets/expiry_chip.dart';
import '../../../l10n/l10n.dart';

/// Giris belgesi detayi: satirlar, parti/seri/SKT dokumu ve iptal.
class ReceiptDetailPage extends StatelessWidget {
  const ReceiptDetailPage({super.key, required this.id, this.repository});
  final String id;
  final StockRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ReceiptDetailCubit(repository ?? StockRepository(), id)..load(),
      child: Scaffold(
        body: BlocBuilder<ReceiptDetailCubit, DocState>(builder: (context, s) {
          if (s.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.data == null) {
            return HanioError(
                message: s.error,
                onRetry: context.read<ReceiptDetailCubit>().load);
          }
          final code = '${(s.data!['receipt'] as Map?)?['code'] ?? ''}';
          return ShellTitle(
            title: code.isEmpty ? null : code,
            child: RefreshIndicator(
              onRefresh: () async {
                final err = await context.read<ReceiptDetailCubit>().refresh();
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

  Future<void> _cancel(BuildContext context) async {
    final ok = await confirmAction(context,
        title: context.l10n.stockReceiptCancelTitle,
        message: context.l10n.stockReceiptCancelMessage,
        confirmLabel: context.l10n.stockReceiptCancelButton);
    if (!ok || !context.mounted) return;
    final err = await context.read<ReceiptDetailCubit>().cancel();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? context.l10n.stockReceiptCancelled)));
  }

  Widget _content(BuildContext context, DocState s) {
    final p = context.palette;
    final r = Map<String, dynamic>.from(s.data!['receipt'] as Map);
    final lines = [
      for (final e in (s.data!['lines'] as List? ?? const []))
        Map<String, dynamic>.from(e as Map)
    ];
    final cancelled = r['status'] == 'cancelled';
    final cost = (r['total_cost'] as num?)?.toDouble() ?? 0;
    final supplier = '${r['supplier_name'] ?? ''}';
    final l10n = context.l10n;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: HanioBody(children: [
          HanioCard(
            child: Row(children: [
              const HanioAvatar('',
                  icon: Icons.move_to_inbox_outlined, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${r['code'] ?? ''}', style: context.type.subtitle),
                      const SizedBox(height: 2),
                      Text(
                          [
                            '${r['warehouse_name'] ?? ''}',
                            dayLabel(parseDay(r['received_at'])),
                          ].join(' · '),
                          style: context.type.label.copyWith(
                              fontWeight: FontWeight.w400, color: p.ink3)),
                    ]),
              ),
              cancelled
                  ? HanioChip(l10n.stockReceiptStatusCancelled,
                      tone: HanioTone.danger)
                  : HanioChip(l10n.stockReceiptStatusIn, tone: HanioTone.teal),
            ]),
          ),
          if (cancelled)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
              child: Text(
                  l10n.stockReceiptCancelledNote(dayText(r['cancelled_at'])),
                  style: context.type.label.copyWith(color: p.danger)),
            ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            HanioButton(l10n.stockReceiptWarehouseButton,
                icon: Icons.warehouse_outlined,
                tone: HanioTone.neutral,
                onPressed: () =>
                    context.goWarehouseDetail('${r['warehouse_id']}')),
            if (supplier.isNotEmpty)
              HanioButton(l10n.stockReceiptSupplierButton,
                  icon: Icons.person_outline,
                  tone: HanioTone.neutral,
                  onPressed: () =>
                      context.goPartnerDetail('${r['supplier_id']}')),
          ]),
          HanioSectionCard(
            label: l10n.stockReceiptDocSection,
            child: Column(children: [
              _row(context, p, l10n.stockReceiptSupplier,
                  supplier.isEmpty ? '—' : supplier),
              _row(context, p, l10n.stockReceiptDocNo,
                  '${r['document_no'] ?? '—'}'),
              _row(context, p, l10n.stockReceiptDate,
                  dayLabel(parseDay(r['received_at']))),
              _row(context, p, l10n.stockReceiptTotalQty,
                  qty(r['total_quantity'])),
              if (cost > 0)
                _row(context, p, l10n.stockReceiptTotalCost,
                    money(cost, currency: 'TRY')),
              if ('${r['note'] ?? ''}'.isNotEmpty)
                _row(context, p, l10n.stockReceiptNote, '${r['note']}'),
            ]),
          ),
          HanioSectionCard(
            label: l10n.stockReceiptProductsSection(lines.length),
            child: Column(children: [
              for (var i = 0; i < lines.length; i++)
                _line(context, lines[i], last: i == lines.length - 1),
            ]),
          ),
          if (!cancelled)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    foregroundColor: p.danger,
                    side: BorderSide(color: p.danger)),
                onPressed: s.busy ? null : () => _cancel(context),
                icon: s.busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.undo),
                label: Text(l10n.stockReceiptCancelButton),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, AppPalette p, String k, String v) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Text(k, style: context.type.bodySm.copyWith(color: p.ink3)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(v,
                textAlign: TextAlign.right,
                style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
          ),
        ]),
      );

  Widget _line(BuildContext context, Map<String, dynamic> l,
      {required bool last}) {
    final p = context.palette;
    final lots = [
      for (final e in (l['lots'] as List? ?? const []))
        Map<String, dynamic>.from(e as Map)
    ];
    final cost = (l['unit_cost'] as num?)?.toDouble();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: last
          ? null
          : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${l['product_name'] ?? ''}',
                  style:
                      context.type.body.copyWith(fontWeight: FontWeight.w800)),
              Text(
                  [
                    '${l['product_sku'] ?? ''}',
                    if (cost != null)
                      '${money(cost, currency: '${l['currency']}')} / ${l['unit']}',
                  ].where((e) => e.isNotEmpty).join(' · '),
                  style: context.type.caption),
            ]),
          ),
          Text('${qty(l['quantity'])} ${l['unit'] ?? ''}',
              style: context.type.button),
        ]),
        if (lots.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final x in lots)
              LotChip(
                  label: '${x['serial_no'] ?? x['lot_no'] ?? ''}'
                      '${x['serial_no'] == null ? ' × ${qty(x['quantity'])}' : ''}',
                  expiry: parseDay(x['expiry_date'])),
          ]),
        ],
      ]),
    );
  }
}
