import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/stock_repository.dart';
import '../logic/stock_cubits.dart';
import '../stock_module.dart';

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
      final children = <Widget>[
        Wrap(spacing: 8, runSpacing: 8, children: [
          HanioButton('Stok girişi',
              icon: Icons.move_to_inbox_outlined,
              onPressed: () =>
                  context.goNewStockReceipt(warehouseId: warehouseId)),
          HanioButton('SKT yaklaşan',
              icon: Icons.event_busy_outlined,
              tone: HanioTone.neutral,
              onPressed: () => context.goStockExpiring()),
          HanioButton('Sayım',
              icon: Icons.fact_check_outlined,
              tone: HanioTone.neutral,
              onPressed: () => context.goStockCounts()),
        ]),
        HanioFilterChips(
          filters: const [
            HanioFilter('', 'Tümü'),
            HanioFilter('active', 'Geçerli'),
            HanioFilter('cancelled', 'İptal edilen'),
          ],
          selected: s.filter,
          onSelect: cubit.setFilter,
        ),
        if (warehouseId != null)
          Row(children: [
            Expanded(
              child: Text(
                  'Depo: ${s.items.isEmpty ? 'seçili depo' : (s.items.first['warehouse_name'] ?? 'seçili depo')}',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.palette.ink2)),
            ),
            TextButton.icon(
                onPressed: () => context.goStockReceipts(),
                icon: const Icon(Icons.close, size: 16),
                label: const Text('Tüm depolar')),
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
          title: 'Henüz giriş belgesi yok',
          subtitle:
              'Tedarikçiden gelen malı irsaliye numarası, parti ve SKT ile tek belgede depoya alın.',
          action: HanioButton('Stok girişi',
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
            noun: 'belge'));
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
  return HanioListCard(
    onTap: () => context.goStockReceiptDetail('${m['id']}'),
    leading: const HanioAvatar('', icon: Icons.move_to_inbox_outlined),
    title: Text(supplier.isEmpty ? '${m['code'] ?? 'Giriş'}' : supplier,
        maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(
        [
          '${m['code'] ?? ''}',
          if (doc.isNotEmpty) doc,
          date,
        ].join(' · '),
        maxLines: 1),
    trailing: cancelled
        ? const HanioChip('İptal', tone: HanioTone.danger)
        : HanioChip('${m['warehouse_name'] ?? ''}', tone: HanioTone.teal),
    footer: Row(children: [
      Expanded(
        child: Text(
            '${m['line_count'] ?? 0} kalem · ${qty(m['total_quantity'])} adet',
            style: TextStyle(fontSize: 12.5, color: p.ink3)),
      ),
      if (cost > 0)
        Text(money(cost),
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: cancelled ? p.ink3 : p.onSurface)),
    ]),
  );
}
