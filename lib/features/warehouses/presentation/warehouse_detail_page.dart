import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../stock/stock_module.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_detail_cubit.dart';
import '../logic/warehouse_report_cubit.dart';
import 'warehouses_list_page.dart' show warehouseTypeLabel, warehouseIcon;
import 'widgets/stock_op_dialog.dart';
import 'widgets/stock_report_card.dart';
import 'widgets/warehouse_movements_card.dart';
import 'widgets/warehouse_stocks_card.dart';
import '../../../l10n/l10n.dart';

class WarehouseDetailPage extends StatelessWidget {
  const WarehouseDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final repo = WarehouseRepository();
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => WarehouseDetailCubit(repo, id)),
        BlocProvider(create: (_) => WarehouseReportCubit(repo, id)),
      ],
      child: RouteReloadListener(
        onReappear: (ctx) {
          ctx.read<WarehouseDetailCubit>().load(silent: true);
          ctx.read<WarehouseReportCubit>().load();
        },
        child: _DetailView(id: id),
      ),
    );
  }
}

class _DetailView extends StatefulWidget {
  const _DetailView({required this.id});
  final String id;

  @override
  State<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<_DetailView> {
  String get id => widget.id;

  /// Pasife alma / aktif etme ya da sayim acma suruyor.
  bool _busy = false;

  Future<void> _edit(BuildContext context, Map<String, dynamic> w) async {
    final cfg = moduleByKey('warehouses')!;
    final repo = WarehouseRepository();
    await openCrudForm(context, config: cfg, initial: w, onSave: (b) async {
      try {
        await repo.update(id, b);
        return null;
      } catch (e) {
        return apiErrorMessage(e);
      }
    });
    if (context.mounted) {
      context.read<WarehouseDetailCubit>().load(silent: true);
    }
  }

  /// Depo silinmez: pasife alinir (stok ve hareket gecmisi korunur) ya da
  /// yeniden aktif edilir. Stogu olan depo pasife alinamaz (API reddeder).
  Future<void> _toggleActive(BuildContext context, bool active) async {
    if (_busy) return;
    if (active) {
      final ok = await confirmAction(context,
          title: context.l10n.warehousesDeactivateTitle,
          message: context.l10n.warehousesDeactivateMessage,
          confirmLabel: context.l10n.warehousesDeactivate);
      if (!ok || !context.mounted) return;
    }
    setState(() => _busy = true);
    final err = await context.read<WarehouseDetailCubit>().setActive(!active);
    if (!context.mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ??
            (active
                ? context.l10n.warehousesDeactivated
                : context.l10n.warehousesReactivated))));
  }

  Future<void> _stockOp(BuildContext context, Map<String, String> names,
      {String type = 'out'}) async {
    final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => StockOpDialog(
            warehouseId: id,
            names: names,
            stocks: context.read<WarehouseDetailCubit>().state.stocks,
            initialType: type));
    if (ok == true && context.mounted) {
      context.read<WarehouseDetailCubit>().load(silent: true);
      context.read<WarehouseReportCubit>().load();
    }
  }

  /// Yeni sayim acar (depoda acik sayim varsa API reddeder) ve sayim ekranina gider.
  Future<void> _count(BuildContext context) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final countId = await WarehouseRepository().createCount(id);
      if (!context.mounted) return;
      context.goStockCountDetail(countId);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WarehouseDetailCubit, WarehouseDetailState>(
      builder: (context, state) {
        final loaded = state.status == WarehouseDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(
                    tooltip: context.l10n.warehousesMovementsButton,
                    icon: const Icon(Icons.receipt_long_outlined),
                    onPressed: () => context.goStockMovements(warehouseId: id)),
                IconButton(
                    tooltip: context.l10n.warehousesEdit,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, state.warehouse)),
                IconButton(
                    tooltip: state.active
                        ? context.l10n.warehousesDeactivate
                        : context.l10n.warehousesActivate,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(state.active
                            ? Icons.archive_outlined
                            : Icons.unarchive_outlined),
                    onPressed: _busy
                        ? null
                        : () => _toggleActive(context, state.active)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          WarehouseDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          WarehouseDetailStatus.error => HanioError(
              message: state.error,
              onRetry: context.read<WarehouseDetailCubit>().load),
          WarehouseDetailStatus.loaded => RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  context.read<WarehouseDetailCubit>().load(silent: true),
                  context.read<WarehouseReportCubit>().load(),
                ]);
              },
              child: _content(context, state)),
        };
        final name = '${state.warehouse['name'] ?? ''}';
        return ShellTitle(
          title: loaded && name.isNotEmpty ? name : null,
          child: Scaffold(
            body: Column(children: [
              PageActionBar(actions: actions),
              Expanded(child: body)
            ]),
          ),
        );
      },
    );
  }

  Widget _content(BuildContext context, WarehouseDetailState state) {
    final wide = isWide(context);
    final w = state.warehouse;
    final type = (w['type'] ?? '').toString();
    final city = (w['city'] ?? '').toString();
    final totalQty = state.stocks
        .fold<double>(0, (s, e) => s + (parseNum(e['quantity']) ?? 0));
    final low = state.stocks.where(isLowStock).length;

    final l = context.l10n;
    final head = _headerCard(context, w, type, city, active: state.active);
    final kpis = HanioKpiGrid(tiles: [
      HanioKpiTile(
          label: l.warehousesKpiProductKinds, value: '${state.stocks.length}'),
      HanioKpiTile(label: l.warehousesKpiTotalQty, value: qty(totalQty)),
      HanioKpiTile(
          label: l.warehousesKpiCritical,
          value: '$low',
          valueColor: low > 0 ? context.palette.danger : null),
      HanioKpiTile(
          label: l.warehousesKpiExpiring,
          // SKT sayisi alinamadiysa "0" gosterme.
          value: state.expiringError != null
              ? '—'
              : state.expired > 0
                  ? l.warehousesKpiExpiringWithExpired(
                      state.expiring, state.expired)
                  : '${state.expiring}',
          valueColor: state.expiring > 0 ? context.palette.danger : null),
      HanioKpiTile(
          label: l.warehousesKpiStockValue,
          value: money(state.stockValue, currency: 'TRY')),
      HanioKpiTile(
          label: l.warehousesKpiRegion, value: city.isEmpty ? '—' : city),
    ]);
    final ops = _stockOpsCard(context, state);
    final info = _infoCard(context, w, type, city);
    final stocks = WarehouseStocksCard(warehouseId: id, stocks: state.stocks);
    final moves = WarehouseMovementsCard(
      warehouseId: id,
      movements: state.movements,
      error: state.movementsError,
      onRetry: () => context.read<WarehouseDetailCubit>().load(silent: true),
      names: state.names,
      onSeeAll: () => context.goStockMovements(warehouseId: id),
    );
    const report = StockReportCard();
    final editBtn = SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: () => _edit(context, state.warehouse),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: Text(l.warehousesEditButton),
      ),
    );

    if (wide) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    head,
                    const SizedBox(height: 16),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  report,
                                  const SizedBox(height: 16),
                                  stocks,
                                ]),
                          ),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 340,
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  kpis,
                                  const SizedBox(height: 16),
                                  ops,
                                  const SizedBox(height: 16),
                                  moves,
                                  const SizedBox(height: 16),
                                  info,
                                  const SizedBox(height: 16),
                                  editBtn,
                                ]),
                          ),
                        ]),
                  ]),
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
      children: [
        head,
        const SizedBox(height: 12),
        kpis,
        const SizedBox(height: 12),
        ops,
        const SizedBox(height: 12),
        stocks,
        const SizedBox(height: 12),
        moves,
        const SizedBox(height: 12),
        report,
        const SizedBox(height: 12),
        info,
        const SizedBox(height: 14),
        editBtn,
      ],
    );
  }

  BoxDecoration _cardDeco(BuildContext context) {
    final p = context.palette;
    return BoxDecoration(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: p.line),
      boxShadow: p.shadowSm,
    );
  }

  Widget _headerCard(
      BuildContext context, Map<String, dynamic> w, String type, String city,
      {required bool active}) {
    final p = context.palette;
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.all(18),
      child: Row(children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: p.primaryTint, borderRadius: BorderRadius.circular(15)),
          child: Icon(warehouseIcon(type), color: p.primaryInk, size: 25),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (w['name'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.subtitle,
                ),
                if (city.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(city,
                      style: context.type.bodySm.copyWith(color: p.ink3)),
                ],
              ]),
        ),
        const SizedBox(width: 10),
        if (!active) ...[
          HanioChip(context.l10n.warehousesInactive, tone: HanioTone.danger),
          const SizedBox(width: 6),
        ],
        _chip(context, warehouseTypeLabel(context.l10n, type)),
      ]),
    );
  }

  Widget _chip(BuildContext context, String label) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
          color: p.primaryTint, borderRadius: BorderRadius.circular(999)),
      child: Text(label,
          style: context.type.caption
              .copyWith(fontWeight: FontWeight.w800, color: p.primaryInk)),
    );
  }

  Widget _stockOpsCard(BuildContext context, WarehouseDetailState state) {
    final p = context.palette;
    if (!state.active) {
      return Container(
        decoration: _cardDeco(context),
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(Icons.archive_outlined, color: p.ink3),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.l10n.warehousesInactiveOpsHint,
                style: context.type.bodySm),
          ),
          TextButton(
              onPressed: _busy ? null : () => _toggleActive(context, false),
              child: Text(context.l10n.warehousesActivate)),
        ]),
      );
    }
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.l10n.warehousesStockOpsTitle, style: context.type.button),
        const SizedBox(height: 11),
        Row(children: [
          Expanded(
            child: _opButton(
              context,
              icon: Icons.move_to_inbox_outlined,
              label: context.l10n.warehousesOpIn,
              primary: true,
              onTap: () => context.goNewStockReceipt(warehouseId: id),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _opButton(
              context,
              icon: Icons.arrow_upward,
              label: context.l10n.warehousesOpOut,
              primary: false,
              onTap: () => _stockOp(context, state.names),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: _opButton(
              context,
              icon: Icons.swap_horiz,
              label: context.l10n.warehousesOpTransfer,
              primary: false,
              onTap: () => _stockOp(context, state.names, type: 'transfer'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _opButton(
              context,
              icon: Icons.fact_check_outlined,
              label: context.l10n.warehousesOpCount,
              primary: false,
              busy: _busy,
              onTap: () => _count(context),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          TextButton.icon(
            onPressed: () => context.goStockExpiring(warehouseId: id),
            icon: const Icon(Icons.event_busy_outlined, size: 18),
            label: Text(context.l10n.warehousesExpiringLink),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: () => context.goStockReceipts(warehouseId: id),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: Text(context.l10n.warehousesReceiptsLink),
          ),
        ]),
      ]),
    );
  }

  Widget _opButton(BuildContext context,
      {required IconData icon,
      required String label,
      required bool primary,
      bool busy = false,
      required VoidCallback onTap}) {
    final p = context.palette;
    return Material(
      color: primary ? p.primary : p.accentBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: primary
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.accent)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (busy)
              SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: primary ? p.onPrimary : p.accentInk))
            else
              Icon(icon, size: 16, color: primary ? p.onPrimary : p.accentInk),
            const SizedBox(width: 8),
            Text(label,
                style: context.type.body.copyWith(
                    fontWeight: FontWeight.w800,
                    color: primary ? p.onPrimary : p.accentInk)),
          ]),
        ),
      ),
    );
  }

  Widget _infoCard(
      BuildContext context, Map<String, dynamic> w, String type, String city) {
    final p = context.palette;
    final l = context.l10n;
    final rows = <(String, String)>[
      (l.warehousesInfoType, warehouseTypeLabel(context.l10n, type)),
      (l.warehousesInfoCity, city),
      (l.warehousesInfoAddress, (w['address'] ?? '').toString()),
      (l.warehousesInfoPhone, (w['phone'] ?? '').toString()),
      (l.warehousesInfoPlate, (w['vehicle_plate'] ?? '').toString()),
    ].where((r) => r.$2.trim().isNotEmpty).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.warehousesInfoTitle,
            style: context.type.caption
                .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
        const SizedBox(height: 12),
        for (int i = 0; i < rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: i == rows.length - 1
                ? null
                : BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.line))),
            child: Row(children: [
              Text(rows[i].$1,
                  style: context.type.bodySm.copyWith(color: p.ink3)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  rows[i].$2,
                  textAlign: TextAlign.right,
                  style:
                      context.type.body.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}
