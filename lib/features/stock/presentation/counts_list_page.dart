import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../warehouses/warehouses_module.dart';
import '../data/stock_repository.dart';
import '../logic/stock_cubits.dart';
import '../stock_module.dart';
import '../../../l10n/l10n.dart';

String countStatusLabel(AppLocalizations l, String status) => switch (status) {
      'draft' => l.stockCountStatusDraft,
      'completed' => l.stockCountStatusCompleted,
      'cancelled' => l.stockCountStatusCancelled,
      _ => status,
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

class _Body extends StatefulWidget {
  const _Body({required this.repo});
  final StockRepository repo;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  bool _busy = false;

  /// Depo secip yeni sayim acar. Depo listesi yuklenemezse hata + tekrar
  /// dene; aktif depo yoksa "Depo ekle" onerilir.
  Future<void> _new() async {
    if (_busy) return;
    final cubit = context.read<CountListCubit>();
    setState(() => _busy = true);
    try {
      Map<String, String> wh;
      try {
        wh = await widget.repo.warehouseNames(activeOnly: true);
      } catch (e) {
        if (!mounted) return;
        final retry = await confirmAction(context,
            title: context.l10n.stockWarehousesLoadError,
            message: apiErrorMessage(e),
            confirmLabel: context.l10n.commonRetry,
            destructive: false);
        if (retry && mounted) {
          setState(() => _busy = false);
          return await _new();
        }
        return;
      }
      if (!mounted) return;
      if (wh.isEmpty) {
        final add = await confirmAction(context,
            title: context.l10n.stockNoActiveWarehouse,
            message: context.l10n.stockCountNeedsWarehouse,
            confirmLabel: context.l10n.stockAddWarehouse,
            destructive: false);
        if (add && mounted) context.goWarehouses();
        return;
      }
      final picked = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(context.l10n.stockCountPickWarehouse),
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
      if (picked == null || !mounted) return;
      final r = await cubit.create(picked);
      if (!mounted) return;
      if (r.error != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(r.error!)));
        return;
      }
      context.goStockCountDetail(r.id!);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CountListCubit, PagedState>(builder: (context, s) {
      final cubit = context.read<CountListCubit>();
      final p = context.palette;
      final l = context.l10n;
      final children = <Widget>[
        Wrap(spacing: 8, runSpacing: 8, children: [
          HanioButton(l.stockCountNew,
              icon: Icons.fact_check_outlined, loading: _busy, onPressed: _new),
        ]),
        HanioFilterChips(
          filters: [
            HanioFilter('', l.stockFilterAll),
            HanioFilter('draft', l.stockCountStatusDraft),
            HanioFilter('completed', l.stockCountFilterCompleted),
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
      } else if (s.items.isEmpty && s.filter.isNotEmpty) {
        children.add(HanioNoResults(onClear: () => cubit.setFilter('')));
      } else if (s.items.isEmpty) {
        children.add(HanioEmptyState(
          icon: Icons.fact_check_outlined,
          title: l.stockCountsEmptyTitle,
          subtitle: l.stockCountsEmptySubtitle,
          action: HanioButton(l.stockCountNew,
              icon: Icons.add, loading: _busy, onPressed: _new),
        ));
      } else {
        for (final m in s.items) {
          final st = '${m['status']}';
          children.add(HanioListCard(
            onTap: () => context.goStockCountDetail('${m['id']}'),
            leading: const HanioAvatar('', icon: Icons.fact_check_outlined),
            title: Text('${m['warehouse_name'] ?? ''}'),
            subtitle: Text(
                '${m['code'] ?? ''} · ${dayText(m['completed_at'] ?? m['created_at'])}'),
            trailing: HanioChip(countStatusLabel(l, st),
                tone: switch (st) {
                  'draft' => HanioTone.amber,
                  'completed' => HanioTone.teal,
                  _ => HanioTone.neutral,
                }),
            footer: Text(
                l.stockCountProgress('${m['counted_count'] ?? 0}',
                    '${m['line_count'] ?? 0}', '${m['diff_count'] ?? 0}'),
                style: context.type.label
                    .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
          ));
        }
        children.add(HanioPager(
            page: s.page,
            pageSize: PagedState.pageSize,
            total: s.total,
            onPage: (pg) => cubit.load(page: pg),
            noun: l.stockCountPagerNoun));
      }
      return RefreshIndicator(
          onRefresh: () => cubit.load(), child: HanioBody(children: children));
    });
  }
}
