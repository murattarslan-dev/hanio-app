import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../stock/stock_module.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_list_cubit.dart';
import '../warehouses_module.dart';
import '../../../l10n/l10n.dart';

String warehouseTypeLabel(AppLocalizations l, String type) => switch (type) {
      'main' => l.warehousesTypeMain,
      'vehicle' => l.warehousesTypeVehicle,
      'store' => l.warehousesTypeStore,
      _ => type,
    };

IconData warehouseIcon(String type) => switch (type) {
      'vehicle' => Icons.local_shipping_outlined,
      'store' => Icons.storefront_outlined,
      _ => Icons.warehouse_outlined,
    };

/// Tip başına (zemin, ön) renk çifti — yalnızca palette token'ları.
({Color bg, Color fg}) _typeStyle(AppPalette p, String type) => switch (type) {
      'vehicle' => (bg: p.accentBg, fg: p.accentInk),
      'store' => (bg: p.surfaceAlt, fg: p.ink2),
      _ => (bg: p.primaryTint, fg: p.primaryInk),
    };

class WarehousesListPage extends StatelessWidget {
  const WarehousesListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WarehouseListCubit(WarehouseRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<WarehouseListCubit>().load(),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cfg = moduleByKey('warehouses')!;
  final repo = WarehouseRepository();
  await openCrudForm(context, config: cfg, onSave: (b) async {
    try {
      await repo.create(b);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  });
  if (context.mounted) context.read<WarehouseListCubit>().load();
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final filters = [
      HanioFilter('', l.warehousesFilterAll),
      HanioFilter('main', l.warehousesTypeMain),
      HanioFilter('vehicle', l.warehousesTypeVehicle),
      HanioFilter('store', l.warehousesTypeStore),
      HanioFilter(inactiveFilter, l.warehousesInactive),
    ];
    final current = context.select((WarehouseListCubit c) => c.state.filter);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: HanioFilterChips(
        filters: filters,
        selected: current,
        onSelect: context.read<WarehouseListCubit>().setFilter,
      ),
    );
  }
}

/// Liste bos: filtre aktifse "sonuc yok", degilse "Depo ekle" cagrisi.
Widget _empty(BuildContext context, String filter) => filter.isNotEmpty
    ? HanioNoResults(
        onClear: () => context.read<WarehouseListCubit>().setFilter(''))
    : HanioEmptyState(
        icon: Icons.warehouse_outlined,
        title: context.l10n.warehousesEmptyTitle,
        subtitle: context.l10n.warehousesEmptySubtitle,
        action: HanioButton(context.l10n.warehousesAddButton,
            icon: Icons.add, onPressed: () => _openCreate(context)),
      );

// DESKTOP
class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Text(context.l10n.warehousesListTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<WarehouseListCubit, WarehouseListState>(
              builder: (_, s) =>
                  Text('· ${s.total}', style: context.type.caption)),
          const Spacer(),
          OutlinedButton.icon(
              onPressed: () => context.goStockMovements(),
              icon: const Icon(Icons.receipt_long_outlined),
              label: Text(context.l10n.warehousesMovementsButton)),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.warehousesAddShort)),
        ]),
      ),
      const _FilterBar(),
      const Expanded(child: _Table()),
      const _Pager(),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, state) {
        if (state.status == WarehouseListStatus.loading &&
            state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == WarehouseListStatus.error) {
          return _errBox(context, state.error);
        }
        Widget head(String t, int flex) => Expanded(
            flex: flex,
            child: Text(t,
                style: context.type.micro
                    .copyWith(fontWeight: FontWeight.w700, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: p.surfaceAlt,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  head(context.l10n.warehousesColName, 4),
                  head(context.l10n.warehousesColType, 2),
                  head(context.l10n.warehousesColCity, 3),
                  head(context.l10n.warehousesColPlate, 2),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 480),
                              child: _empty(context, state.filter)),
                        ),
                      )
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: p.line),
                        itemBuilder: (_, i) => _row(context, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final type = (m['type'] ?? '').toString();
    final st = _typeStyle(p, type);
    return InkWell(
      onTap: () => context.goWarehouseDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 4,
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration:
                      BoxDecoration(color: st.bg, shape: BoxShape.circle),
                  child: Icon(warehouseIcon(type), color: st.fg, size: 18),
                ),
                const SizedBox(width: 11),
                Flexible(
                    child: Text((m['name'] ?? '').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: p.onSurface))),
              ])),
          Expanded(
              flex: 2,
              child: m['is_active'] == false
                  ? _tag(context, context.l10n.warehousesInactive, p.dangerBg,
                      p.danger)
                  : _tag(context, warehouseTypeLabel(context.l10n, type), st.bg,
                      st.fg)),
          Expanded(
              flex: 3,
              child: Text((m['city'] ?? '—').toString(),
                  style: context.type.bodySm.copyWith(color: p.ink3))),
          Expanded(
              flex: 2,
              child: Text((m['vehicle_plate'] ?? '—').toString(),
                  style: context.type.bodySm.copyWith(color: p.ink3))),
          SizedBox(
              width: 34,
              child: Icon(Icons.chevron_right, size: 18, color: p.ink3)),
        ]),
      ),
    );
  }
}

// MOBILE
class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ShellAppBarActions(
        actions: () => [ShellAddAction(onPressed: () => _openCreate(context))],
        child: Column(children: [
          PageActionBar(actions: [
            IconButton(
                tooltip: context.l10n.warehousesMovementsTooltip,
                icon: const Icon(Icons.receipt_long_outlined),
                onPressed: () => context.goStockMovements()),
          ]),
          const _FilterBar(),
          const Expanded(child: _Cards()),
        ]),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, state) {
        if (state.status == WarehouseListStatus.loading &&
            state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == WarehouseListStatus.error) {
          return _errBox(context, state.error);
        }
        final cubit = context.read<WarehouseListCubit>();
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
            children: [
              if (state.items.isEmpty)
                _empty(context, state.filter)
              else ...[
                for (final m in state.items) _card(context, m),
                const SizedBox(height: 4),
                const _Pager(),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final type = (m['type'] ?? '').toString();
    final st = _typeStyle(p, type);
    final city = (m['city'] ?? '').toString();
    final plate = (m['vehicle_plate'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.goWarehouseDetail('${m['id']}'),
          child: Ink(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
              boxShadow: p.shadowSm,
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text((m['name'] ?? '').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.type.title),
                              const SizedBox(height: 1),
                              Text(city.isEmpty ? '—' : city,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.type.label.copyWith(
                                      fontWeight: FontWeight.w400,
                                      color: p.ink3)),
                            ]),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: st.bg,
                            borderRadius: BorderRadius.circular(13)),
                        child:
                            Icon(warehouseIcon(type), color: st.fg, size: 21),
                      ),
                    ]),
                    const SizedBox(height: 11),
                    Container(
                      padding: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: p.line))),
                      child: Row(children: [
                        Expanded(
                          child: plate.isEmpty
                              ? const SizedBox.shrink()
                              : Text(plate,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.type.bodySm.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: p.onSurface)),
                        ),
                        m['is_active'] == false
                            ? _tag(context, context.l10n.warehousesInactive,
                                p.dangerBg, p.danger)
                            : _tag(
                                context,
                                warehouseTypeLabel(context.l10n, type),
                                st.bg,
                                st.fg),
                      ]),
                    ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _tag(BuildContext context, String t, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(t,
          style: context.type.caption
              .copyWith(fontWeight: FontWeight.w800, color: fg)),
    );

Widget _errBox(BuildContext context, String? err) => HanioError(
    message: err, onRetry: () => context.read<WarehouseListCubit>().load());

class _Pager extends StatelessWidget {
  const _Pager();
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, s) => HanioPager(
        page: s.page,
        pageSize: s.pageSize,
        total: s.total,
        inline: !isWide(context),
        noun: context.l10n.warehousesPagerNoun,
        onPage: context.read<WarehouseListCubit>().setPage,
      ),
    );
  }
}
