import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../logic/dashboard_cubit.dart';
import '../../../logic/kpi_layout.dart';
import 'kpi_catalog.dart';
import 'kpi_def.dart';
import 'kpi_grid.dart';
import 'kpi_visuals.dart';

/// Kart paleti: modul sekmeleri, gercek verili onizleme, boyut secimi.
/// Her kart dashboard'da bir kez bulunur ("Eklendi").
Future<void> showKpiPalette(BuildContext context) {
  final cubit = context.read<DashboardCubit>();
  cubit.ensureMetrics(kKpiCatalog.map((d) => d.id));
  return showModalBottomSheet<void>(
    context: context,
    // Kok navigator: kabugun yuzen hub'i sheet'in ustunde kalmasin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.background,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => BlocProvider.value(
      value: cubit,
      child:
          const FractionallySizedBox(heightFactor: 0.9, child: _KpiPalette()),
    ),
  );
}

class _KpiPalette extends StatelessWidget {
  const _KpiPalette();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DefaultTabController(
      length: KpiModule.values.length,
      child: Column(children: [
        const SizedBox(height: 10),
        Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: p.line2, borderRadius: BorderRadius.circular(9))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kart ekle',
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: p.onSurface)),
                    const SizedBox(height: 2),
                    Text(
                        'Her kart panelde bir kez yer alır. Boyutu sonradan da değiştirebilirsin.',
                        style: TextStyle(fontSize: 12.5, color: p.ink2)),
                  ]),
            ),
            IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                tooltip: 'Kapat'),
          ]),
        ),
        TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: p.primary,
          unselectedLabelColor: p.ink2,
          indicatorColor: p.primary,
          dividerColor: p.line,
          tabs: [
            for (final m in KpiModule.values)
              Tab(
                  icon: Icon(m.icon, size: 18),
                  text: m.label,
                  iconMargin: const EdgeInsets.only(bottom: 2))
          ],
        ),
        Expanded(
          child: TabBarView(children: [
            for (final m in KpiModule.values)
              _ModuleTab(defs: [
                for (final d in kKpiCatalog)
                  if (d.module == m) d
              ]),
          ]),
        ),
      ]),
    );
  }
}

class _ModuleTab extends StatelessWidget {
  const _ModuleTab({required this.defs});
  final List<KpiDef> defs;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Onizleme kutusu: genis kartin (W) gercek olcusu, ekrana sigacak sekilde.
      final cols = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 600 ? 2 : 1);
      const gap = 14.0;
      final tileW = (c.maxWidth - 32 - gap * (cols - 1)) / cols;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        child: Wrap(spacing: gap, runSpacing: gap, children: [
          for (final d in defs)
            SizedBox(width: tileW, child: _PaletteTile(def: d)),
        ]),
      );
    });
  }
}

class _PaletteTile extends StatefulWidget {
  const _PaletteTile({required this.def});
  final KpiDef def;

  @override
  State<_PaletteTile> createState() => _PaletteTileState();
}

class _PaletteTileState extends State<_PaletteTile> {
  late KpiSize _size = widget.def.sizes.first;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final def = widget.def;
    final state = context.watch<DashboardCubit>().state;
    final added = state.layout.any((s) => s.id == def.id);
    // Onizleme mobil hucre olculeriyle cizilir, kutuya olceklenir.
    final m = kpiGridMetrics(360);
    const cellW = 174.0;
    final w = cellW * _size.cols + m.gap * (_size.cols - 1);
    final h = m.cellH * _size.rows + m.gap * (_size.rows - 1);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: added ? p.primary.withValues(alpha: 0.5) : p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 170,
          child: Center(
            child: FittedBox(
              child: SizedBox(
                width: w,
                height: h,
                child: KpiCardView(
                  def: def,
                  size: _size,
                  data: KpiData(state.metric(def.id),
                      period: state.period, loading: state.fetching),
                  interactive: false,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Text(def.title,
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
          ),
          if (def.snapshot) const KpiSnapshotTag(),
        ]),
        const SizedBox(height: 2),
        Text(def.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: p.ink2)),
        const SizedBox(height: 10),
        Row(children: [
          if (def.sizes.length > 1)
            Expanded(
              child: Wrap(spacing: 6, children: [
                for (final s in [KpiSize.s, KpiSize.w, KpiSize.l]
                    .where(def.sizes.contains))
                  ChoiceChip(
                    label: Text(s.label),
                    selected: _size == s,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _size = s),
                  ),
              ]),
            )
          else
            Expanded(
                child: Text(_size.label,
                    style: TextStyle(fontSize: 12, color: p.ink3))),
          const SizedBox(width: 8),
          added
              ? OutlinedButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('Eklendi'),
                )
              : FilledButton.icon(
                  onPressed: () => context
                      .read<DashboardCubit>()
                      .addCard(KpiSlot(def.id, _size)),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Ekle'),
                ),
        ]),
      ]),
    );
  }
}
