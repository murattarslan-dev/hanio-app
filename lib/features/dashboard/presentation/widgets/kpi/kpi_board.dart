import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../l10n/l10n.dart';
import '../../../logic/dashboard_cubit.dart';
import '../../../logic/kpi_format.dart';
import 'kpi_catalog.dart';
import 'kpi_grid.dart';
import 'kpi_palette_sheet.dart';

/// Dashboard'un kisisellestirilebilir KPI bolumu: baslik + Duzenle + izgara.
class KpiBoard extends StatelessWidget {
  const KpiBoard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<DashboardCubit, DashboardState>(
      listenWhen: (a, b) =>
          b.error != null &&
          a.error != b.error &&
          b.status == DashboardStatus.loaded,
      listener: (context, s) => ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(s.error!))),
      builder: (context, s) {
        final cubit = context.read<DashboardCubit>();
        final l = context.l10n;
        final header = Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.dashboardKpiBoardTitle,
                  style: context.type.caption.copyWith(
                      fontWeight: FontWeight.w800, letterSpacing: 0.6)),
              Text(
                s.editing ? l.dashboardKpiBoardEditHint : periodLabel(s.period),
                style: context.type.caption.copyWith(color: p.ink2),
              ),
            ]),
          ),
          if (s.fetching && !s.editing)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          if (s.editing)
            FilledButton(
                onPressed: () => cubit.setEditing(false),
                child: Text(l.dashboardKpiDone))
          else
            OutlinedButton.icon(
              onPressed: () => cubit.setEditing(true),
              icon: const Icon(Icons.tune, size: 18),
              label: Text(l.dashboardKpiEdit),
            ),
        ]);

        final Widget grid;
        if (s.layout.isEmpty) {
          grid = Container(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.line2),
            ),
            child: Column(children: [
              Icon(Icons.dashboard_customize_outlined, color: p.ink3, size: 30),
              const SizedBox(height: 8),
              Text(l.dashboardKpiBoardEmptyTitle,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: p.onSurface)),
              const SizedBox(height: 4),
              Text(l.dashboardKpiBoardEmptySubtitle,
                  style:
                      context.type.label.copyWith(fontWeight: FontWeight.w400)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  cubit.setEditing(true);
                  showKpiPalette(context);
                },
                icon: const Icon(Icons.add, size: 18),
                label: Text(l.dashboardKpiAddCard),
              ),
            ]),
          );
        } else {
          grid = KpiGrid(
            layout: s.layout,
            metric: s.metric,
            period: s.period,
            loading: s.fetching,
            editing: s.editing,
            onMove: cubit.moveCard,
            onRemove: (id) {
              final before = s.layout;
              final title =
                  kKpiById[id]?.title(l) ?? l.dashboardKpiCardFallback;
              cubit.removeCard(id);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  content: Text(l.dashboardKpiRemoved(title)),
                  action: SnackBarAction(
                      label: l.commonUndo,
                      onPressed: () => cubit.restoreLayout(before)),
                ));
            },
            onResize: cubit.cycleSize,
          );
        }

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              if (s.editing) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.tonalIcon(
                    onPressed: () => showKpiPalette(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(l.dashboardKpiAddCard),
                  ),
                  TextButton.icon(
                    onPressed: () => _confirmReset(context),
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: Text(l.dashboardKpiResetLayout),
                  ),
                ]),
              ],
              const SizedBox(height: 14),
              grid,
            ]);
      },
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.dashboardKpiResetTitle),
        content: Text(l.dashboardKpiResetMessage),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(l.commonCancelForm)),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.dashboardKpiResetConfirm)),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      context.read<DashboardCubit>().resetLayout();
    }
  }
}
