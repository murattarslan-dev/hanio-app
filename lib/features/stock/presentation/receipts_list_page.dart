import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/stock_repository.dart';
import '../logic/stock_cubits.dart';
import '../stock_module.dart';
import '../../../l10n/l10n.dart';

/// Stok giris belgeleri (SGF-0001). Ustte yeni giris, SKT ve sayim kisayollari.
class ReceiptsListPage extends StatelessWidget {
  const ReceiptsListPage({super.key, this.warehouseId, this.repository});

  /// Verilirse yalniz bu deponun giris belgeleri listelenir.
  final String? warehouseId;
  final StockRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ReceiptListCubit(repository ?? StockRepository(),
          warehouseId: warehouseId)
        ..load(),
      child: Scaffold(body: _Body(warehouseId: warehouseId)),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({this.warehouseId});
  final String? warehouseId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiptListCubit, PagedState>(builder: (context, s) {
      final cubit = context.read<ReceiptListCubit>();
      final l = context.l10n;
      final children = <Widget>[
        Wrap(spacing: 8, runSpacing: 8, children: [
          HanioButton(l.stockReceiptNew,
              icon: Icons.move_to_inbox_outlined,
              onPressed: () =>
                  context.goNewStockReceipt(warehouseId: warehouseId)),
          HanioButton(l.stockExpiringShortcut,
              icon: Icons.event_busy_outlined,
              tone: HanioTone.neutral,
              onPressed: () => context.goStockExpiring()),
          HanioButton(l.stockCountShortcut,
              icon: Icons.fact_check_outlined,
              tone: HanioTone.neutral,
              onPressed: () => context.goStockCounts()),
        ]),
        HanioFilterChips(
          filters: [
            HanioFilter('', l.stockFilterAll),
            HanioFilter('active', l.stockReceiptFilterActive),
            HanioFilter('cancelled', l.stockReceiptFilterCancelled),
          ],
          selected: s.filter,
          onSelect: cubit.setFilter,
        ),
        if (warehouseId != null)
          Row(children: [
            Expanded(
              child: Text(
                  l.stockReceiptsWarehouse(s.items.isEmpty
                      ? l.stockSelectedWarehouse
                      : '${s.items.first['warehouse_name'] ?? l.stockSelectedWarehouse}'),
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w700)),
            ),
            TextButton.icon(
                onPressed: () => context.goStockReceipts(),
                icon: const Icon(Icons.close, size: 16),
                label: Text(l.stockAllWarehouses)),
          ]),
      ];
      if (s.loading && s.items.isEmpty) {
        children.add(const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator())));
      } else if (s.error != null) {
        children.add(HanioError(message: s.error, onRetry: cubit.load));
      } else if (s.items.isEmpty && s.filter.isNotEmpty) {
        children.add(HanioNoResults(onClear: () => cubit.setFilter('')));
      } else if (s.items.isEmpty) {
        children.add(HanioEmptyState(
          icon: Icons.move_to_inbox_outlined,
          title: l.stockReceiptsEmptyTitle,
          subtitle: l.stockReceiptsEmptySubtitle,
          action: HanioButton(l.stockReceiptNew,
              icon: Icons.add,
              onPressed: () =>
                  context.goNewStockReceipt(warehouseId: warehouseId)),
        ));
      } else {
        for (final m in s.items) {
          children.add(receiptCard(context, m));
        }
        children.add(HanioPager(
            page: s.page,
            pageSize: PagedState.pageSize,
            total: s.total,
            onPage: (p) => cubit.load(page: p),
            noun: l.stockReceiptPagerNoun));
      }
      return RefreshIndicator(
          onRefresh: () => cubit.load(), child: HanioBody(children: children));
    });
  }
}

/// Giris belgesi liste karti.
Widget receiptCard(BuildContext context, Map<String, dynamic> m) {
  final p = context.palette;
  final cancelled = m['status'] == 'cancelled';
  final date = dayLabel(parseDay(m['received_at']));
  final supplier = '${m['supplier_name'] ?? ''}';
  final doc = '${m['document_no'] ?? ''}';
  final cost = (m['total_cost'] as num?)?.toDouble() ?? 0;
  final l = context.l10n;
  return HanioListCard(
    onTap: () => context.goStockReceiptDetail('${m['id']}'),
    leading: const HanioAvatar('', icon: Icons.move_to_inbox_outlined),
    title: Text(
        supplier.isEmpty
            ? '${m['code'] ?? l.stockReceiptFallbackTitle}'
            : supplier,
        maxLines: 1,
        overflow: TextOverflow.ellipsis),
    subtitle: Text(
        [
          '${m['code'] ?? ''}',
          if (doc.isNotEmpty) doc,
          date,
        ].join(' · '),
        maxLines: 1),
    trailing: cancelled
        ? HanioChip(l.stockCancelledChip, tone: HanioTone.danger)
        : HanioChip('${m['warehouse_name'] ?? ''}', tone: HanioTone.teal),
    footer: Row(children: [
      Expanded(
        child: Text(
            l.stockReceiptCardSummary(
                '${m['line_count'] ?? 0}', qty(m['total_quantity'])),
            style: context.type.label
                .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
      ),
      if (cost > 0)
        Text(money(cost, currency: 'TRY'),
            style: context.type.body.copyWith(
                fontWeight: FontWeight.w800,
                color: cancelled ? p.ink3 : p.onSurface)),
    ]),
  );
}
