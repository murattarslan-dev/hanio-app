import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../products/products_module.dart';
import '../data/stock_repository.dart';
import '../logic/stock_cubits.dart';
import '../logic/stock_lots.dart';
import 'widgets/expiry_chip.dart';

/// SKT'si yaklasan ve gecmis stok (parti/seri), SKT'ye gore sirali.
/// Pencere secilir (30/60/90/180 gun); gecmisler her zaman listededir.
class ExpiringPage extends StatelessWidget {
  const ExpiringPage({super.key, this.warehouseId, this.repository});
  final String? warehouseId;
  final StockRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ExpiringCubit(repository ?? StockRepository(),
          warehouseId: warehouseId)
        ..load(),
      child: const Scaffold(body: _Body()),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ExpiringCubit, ExpiringState>(builder: (context, s) {
      final cubit = context.read<ExpiringCubit>();
      final p = context.palette;
      final today = DateTime.now();
      final soon = s.items.length - s.expired;
      final qtySum =
          s.items.fold<double>(0, (a, e) => a + ((e['quantity'] as num?) ?? 0));
      final children = <Widget>[
        HanioKpiGrid(columns: 3, tiles: [
          HanioKpiTile(
              label: 'SKT geçmiş',
              value: '${s.expired}',
              valueColor: s.expired > 0 ? p.danger : null),
          HanioKpiTile(label: '${s.days} gün içinde', value: '$soon'),
          HanioKpiTile(label: 'Toplam miktar', value: qty(qtySum)),
        ]),
        HanioFilterChips(
          filters: const [
            HanioFilter('30', '30 gün'),
            HanioFilter('60', '60 gün'),
            HanioFilter('90', '90 gün'),
            HanioFilter('180', '180 gün'),
          ],
          selected: '${s.days}',
          onSelect: (v) => cubit.load(days: int.parse(v)),
        ),
      ];
      if (s.loading && s.items.isEmpty) {
        children.add(const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator())));
      } else if (s.error != null) {
        children.add(HanioError(message: s.error, onRetry: cubit.load));
      } else if (s.items.isEmpty) {
        children.add(HanioEmptyState(
          icon: Icons.event_available_outlined,
          title: '${s.days} gün içinde SKT\'si dolan stok yok',
          subtitle:
              'Parti ve seri girişlerinde SKT yazılan ürünler burada SKT\'ye göre listelenir.',
        ));
      } else {
        for (final m in s.items) {
          final exp = parseDay(m['expiry_date']);
          final serial = '${m['serial_no'] ?? ''}';
          children.add(HanioListCard(
            onTap: () => context.goProductDetail('${m['product_id']}'),
            leading: HanioAvatar('',
                icon: (m['expired'] == true)
                    ? Icons.event_busy_outlined
                    : Icons.inventory_2_outlined),
            title: Text('${m['product_name'] ?? ''}',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
                [
                  '${m['warehouse_name'] ?? ''}',
                  if ('${m['lot_no'] ?? ''}'.isNotEmpty) 'Lot ${m['lot_no']}',
                  if (serial.isNotEmpty) 'Seri $serial',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            trailing: Text('${qty(m['quantity'])} ${m['unit'] ?? ''}',
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
            footer: exp == null
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: ExpiryChip(exp, today: today)),
          ));
        }
      }
      return RefreshIndicator(
          onRefresh: () => cubit.load(), child: HanioBody(children: children));
    });
  }
}
