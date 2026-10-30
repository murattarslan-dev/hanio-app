import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/stock_repository.dart';
import '../logic/stock_cubits.dart';
import '../stock_module.dart';

const countStatusLabels = {
  'draft': 'Sayılıyor',
  'completed': 'Tamamlandı',
  'cancelled': 'İptal',
};

/// Sayim oturumlari. "Yeni sayım" depo secip sayim listesini acar.
class CountsListPage extends StatelessWidget {
  const CountsListPage({super.key, this.repository});
  final StockRepository? repository;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? StockRepository();
    return BlocProvider(
      create: (_) => CountListCubit(repo)..load(),
      child: Scaffold(body: _Body(repo: repo)),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.repo});
  final StockRepository repo;

  Future<void> _new(BuildContext context) async {
    final cubit = context.read<CountListCubit>();
    Map<String, String> wh = const {};
    try {
      wh = await repo.warehouseNames(activeOnly: true);
    } catch (_) {}
    if (!context.mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Hangi depo sayılacak?'),
        children: [
          for (final e in wh.entries)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, e.key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(e.value),
                )),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    final r = await cubit.create(picked);
    if (!context.mounted) return;
    if (r.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(r.error!)));
      return;
    }
    context.goStockCountDetail(r.id!);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CountListCubit, PagedState>(builder: (context, s) {
      final cubit = context.read<CountListCubit>();
      final p = context.palette;
      final children = <Widget>[
        Wrap(spacing: 8, runSpacing: 8, children: [
          HanioButton('Yeni sayım',
              icon: Icons.fact_check_outlined, onPressed: () => _new(context)),
        ]),
        HanioFilterChips(
          filters: const [
            HanioFilter('', 'Tümü'),
            HanioFilter('draft', 'Sayılıyor'),
            HanioFilter('completed', 'Tamamlanan'),
          ],
          selected: s.filter,
          onSelect: cubit.setFilter,
        ),
      ];
      if (s.loading && s.items.isEmpty) {
        children.add(const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator())));
      } else if (s.error != null) {
        children.add(HanioError(message: s.error, onRetry: cubit.load));
      } else if (s.items.isEmpty) {
        children.add(const HanioEmptyState(
          icon: Icons.fact_check_outlined,
          title: 'Henüz sayım yok',
          subtitle:
              'Sayım, depodaki her ürünü ve partiyi beklenen miktarıyla listeler; farklar nedeniyle stoğa işlenir.',
        ));
      } else {
        for (final m in s.items) {
          final st = '${m['status']}';
          children.add(HanioListCard(
            onTap: () => context.goStockCountDetail('${m['id']}'),
            leading: const HanioAvatar('', icon: Icons.fact_check_outlined),
            title: Text('${m['warehouse_name'] ?? ''}'),
            subtitle: Text(
                '${m['code'] ?? ''} · ${dayLabel(parseDay(m['completed_at'] ?? m['created_at']))}'),
            trailing: HanioChip(countStatusLabels[st] ?? st,
                tone: switch (st) {
                  'draft' => HanioTone.amber,
                  'completed' => HanioTone.teal,
                  _ => HanioTone.neutral,
                }),
            footer: Text(
                '${m['counted_count'] ?? 0}/${m['line_count'] ?? 0} satır sayıldı · ${m['diff_count'] ?? 0} fark',
                style: TextStyle(fontSize: 12.5, color: p.ink3)),
          ));
        }
        children.add(HanioPager(
            page: s.page,
            pageSize: PagedState.pageSize,
            total: s.total,
            onPage: (pg) => cubit.load(page: pg),
            noun: 'sayım'));
      }
      return RefreshIndicator(
          onRefresh: () => cubit.load(), child: HanioBody(children: children));
    });
  }
}
