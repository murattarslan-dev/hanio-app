import 'package:flutter/material.dart';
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
        title: 'Giriş iptal edilsin mi?',
        message:
            'Tüm satırlar aynı parti ve seri numaralarıyla depodan geri çıkarılır. '
            'Bu partilerden çıkış yapıldıysa iptal edilemez. Bu işlem geri alınamaz.',
        confirmLabel: 'Girişi iptal et');
    if (!ok || !context.mounted) return;
    final err = await context.read<ReceiptDetailCubit>().cancel();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? 'Giriş iptal edildi, stok geri alındı')));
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
                      Text('${r['code'] ?? ''}',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: p.onSurface)),
                      const SizedBox(height: 2),
                      Text(
                          [
                            '${r['warehouse_name'] ?? ''}',
                            dayLabel(parseDay(r['received_at'])),
                          ].join(' · '),
                          style: TextStyle(fontSize: 12.5, color: p.ink3)),
                    ]),
              ),
              cancelled
                  ? const HanioChip('İptal edildi', tone: HanioTone.danger)
                  : const HanioChip('Stoğa girdi', tone: HanioTone.teal),
            ]),
          ),
          if (cancelled)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
              child: Text(
                  'Bu belge ${dayText(r['cancelled_at'])} tarihinde iptal edildi; '
                  'satırlar aynı partilerle depodan geri çıkarıldı.',
                  style: TextStyle(
                      fontSize: 12.5,
                      color: p.danger,
                      fontWeight: FontWeight.w700)),
            ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            HanioButton('Depo',
                icon: Icons.warehouse_outlined,
                tone: HanioTone.neutral,
                onPressed: () =>
                    context.goWarehouseDetail('${r['warehouse_id']}')),
            if (supplier.isNotEmpty)
              HanioButton('Tedarikçi',
                  icon: Icons.person_outline,
                  tone: HanioTone.neutral,
                  onPressed: () =>
                      context.goPartnerDetail('${r['supplier_id']}')),
          ]),
          HanioSectionCard(
            label: 'Belge',
            child: Column(children: [
              _row(p, 'Tedarikçi', supplier.isEmpty ? '—' : supplier),
              _row(p, 'İrsaliye / fatura no', '${r['document_no'] ?? '—'}'),
              _row(p, 'Giriş tarihi', dayLabel(parseDay(r['received_at']))),
              _row(p, 'Toplam miktar', qty(r['total_quantity'])),
              if (cost > 0)
                _row(p, 'Toplam maliyet', money(cost, currency: 'TRY')),
              if ('${r['note'] ?? ''}'.isNotEmpty)
                _row(p, 'Not', '${r['note']}'),
            ]),
          ),
          HanioSectionCard(
            label: 'Ürünler · ${lines.length}',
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
                label: const Text('Girişi iptal et'),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _row(AppPalette p, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Text(k, style: TextStyle(fontSize: 13.5, color: p.ink3)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(v,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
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
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              Text(
                  [
                    '${l['product_sku'] ?? ''}',
                    if (cost != null)
                      '${money(cost, currency: '${l['currency']}')} / ${l['unit']}',
                  ].where((e) => e.isNotEmpty).join(' · '),
                  style: TextStyle(fontSize: 12, color: p.ink3)),
            ]),
          ),
          Text('${qty(l['quantity'])} ${l['unit'] ?? ''}',
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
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
