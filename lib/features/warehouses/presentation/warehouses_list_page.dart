import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../stock/stock_module.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_list_cubit.dart';
import '../warehouses_module.dart';

const warehouseTypeLabels = {
  'main': 'Merkez',
  'vehicle': 'Araç',
  'store': 'Mağaza'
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
  static const _filters = [
    ('', 'Tümü'),
    ('main', 'Merkez'),
    ('vehicle', 'Araç'),
    ('store', 'Mağaza')
  ];
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final current = context.select((WarehouseListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Row(children: [
        for (final f in _filters)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => context.read<WarehouseListCubit>().setFilter(f.$1),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: current == f.$1 ? p.primary : p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: current == f.$1 ? p.primary : p.line2),
                ),
                child: Text(
                  f.$2,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: current == f.$1 ? p.onPrimary : p.ink2,
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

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
          Text('Depolar', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<WarehouseListCubit, WarehouseListState>(
              builder: (_, s) => Text('· ${s.total}',
                  style: TextStyle(color: p.ink3, fontSize: 12))),
          const Spacer(),
          OutlinedButton.icon(
              onPressed: () => context.goStockMovements(),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Hareketler')),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: const Text('Ekle')),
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
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.ink3,
                    letterSpacing: .4)));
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
                  head('DEPO', 4),
                  head('TİP', 2),
                  head('ŞEHİR', 3),
                  head('PLAKA', 2),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(
                        child:
                            Text('Depo yok', style: TextStyle(color: p.ink3)))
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
                if (m['is_active'] == false) ...[
                  const SizedBox(width: 8),
                  _tag('Pasif', p.surfaceAlt, p.ink3),
                ],
              ])),
          Expanded(
              flex: 2,
              child: _tag(warehouseTypeLabels[type] ?? type, st.bg, st.fg)),
          Expanded(
              flex: 3,
              child: Text((m['city'] ?? '—').toString(),
                  style: TextStyle(fontSize: 13, color: p.ink3))),
          Expanded(
              flex: 2,
              child: Text((m['vehicle_plate'] ?? '—').toString(),
                  style: TextStyle(fontSize: 13, color: p.ink3))),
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
                tooltip: 'Depo hareketleri',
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
        if (state.items.isEmpty) {
          return Center(
              child: Text('Depo yok', style: TextStyle(color: p.ink3)));
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
          children: [
            for (final m in state.items) _card(context, m),
            const SizedBox(height: 4),
            const _Pager(),
          ],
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
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: p.onSurface)),
                              const SizedBox(height: 1),
                              Text(city.isEmpty ? '—' : city,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      TextStyle(fontSize: 12.5, color: p.ink3)),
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
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: p.onSurface)),
                        ),
                        if (m['is_active'] == false) ...[
                          _tag('Pasif', p.surfaceAlt, p.ink3),
                          const SizedBox(width: 6),
                        ],
                        _tag(warehouseTypeLabels[type] ?? type, st.bg, st.fg),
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

Widget _tag(String t, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(t,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
    );

Widget _errBox(BuildContext context, String? err) {
  final p = context.palette;
  return Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.error_outline, color: p.danger, size: 28),
      const SizedBox(height: 8),
      Text(err ?? 'Hata', style: TextStyle(color: p.onSurface)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<WarehouseListCubit>().load(),
          child: const Text('Tekrar dene')),
    ]),
  );
}

class _Pager extends StatelessWidget {
  const _Pager();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<WarehouseListCubit, WarehouseListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<WarehouseListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget nav(IconData ic, bool on, VoidCallback cb) => IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: on ? cb : null,
            icon: Icon(ic, size: 20));
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(children: [
            Text('$from–$to / ${s.total}',
                style: TextStyle(fontSize: 12, color: p.ink3)),
            const Spacer(),
            nav(Icons.chevron_left, s.page > 1,
                () => cubit.setPage(s.page - 1)),
            Text('${s.page} / ${s.totalPages}',
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
            nav(Icons.chevron_right, s.page < s.totalPages,
                () => cubit.setPage(s.page + 1)),
          ]),
        );
      },
    );
  }
}
