import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../../stock/stock_module.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_detail_cubit.dart';
import '../warehouses_module.dart';
import 'warehouses_list_page.dart' show warehouseTypeLabels, warehouseIcon;
import 'widgets/stock_op_dialog.dart';

class WarehouseDetailPage extends StatelessWidget {
  const WarehouseDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WarehouseDetailCubit(WarehouseRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<WarehouseDetailCubit>().load(),
        child: _DetailView(id: id),
      ),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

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
    if (context.mounted) context.read<WarehouseDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu depo kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: p.danger), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<WarehouseDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.goWarehouses();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _stockOp(BuildContext context, Map<String, String> names) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => StockOpDialog(warehouseId: id, names: names));
    if (ok == true && context.mounted) context.read<WarehouseDetailCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WarehouseDetailCubit, WarehouseDetailState>(
      builder: (context, state) {
        final loaded = state.status == WarehouseDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(tooltip: 'Hareketler', icon: const Icon(Icons.receipt_long_outlined), onPressed: () => context.goStockMovements(warehouseId: id)),
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, state.warehouse)),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          WarehouseDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          WarehouseDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          WarehouseDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final p = context.palette;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.line))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.goWarehouses()),
                const SizedBox(width: 6),
                Text('Depo', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          body: Column(children: [PageActionBar(actions: actions), Expanded(child: body)]),
        );
      },
    );
  }

  Widget _content(BuildContext context, WarehouseDetailState state) {
    final wide = isWide(context);
    final w = state.warehouse;
    final type = (w['type'] ?? '').toString();
    final city = (w['city'] ?? '').toString();

    final head = _headerCard(context, w, type, city);
    final kpis = Row(children: [
      Expanded(child: _kpiCard(context, 'Toplam Ürün', '${state.stocks.length}')),
      const SizedBox(width: 10),
      Expanded(child: _kpiCard(context, 'Bölge', city.isEmpty ? '—' : city)),
    ]);
    final ops = _stockOpsCard(context, state);
    final info = _infoCard(context, w, type, city);
    final stocks = _stocksCard(context, state);
    final editBtn = SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: () => _edit(context, state.warehouse),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Depoyu Düzenle'),
      ),
    );

    if (wide) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                head,
                const SizedBox(height: 16),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      ops,
                      const SizedBox(height: 16),
                      _sectionTitle(context, 'Stok Kalemleri'),
                      const SizedBox(height: 10),
                      stocks,
                    ]),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 320,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      kpis,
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
      children: [
        head,
        const SizedBox(height: 12),
        kpis,
        const SizedBox(height: 12),
        ops,
        const SizedBox(height: 12),
        info,
        const SizedBox(height: 14),
        _sectionTitle(context, 'Stok Kalemleri'),
        const SizedBox(height: 10),
        stocks,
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

  Widget _headerCard(BuildContext context, Map<String, dynamic> w, String type, String city) {
    final p = context.palette;
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.all(18),
      child: Row(children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: p.primaryTint, borderRadius: BorderRadius.circular(15)),
          child: Icon(warehouseIcon(type), color: p.primaryInk, size: 25),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(
              (w['name'] ?? '').toString(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.onSurface),
            ),
            if (city.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(city, style: TextStyle(fontSize: 13, color: p.ink3)),
            ],
          ]),
        ),
        const SizedBox(width: 10),
        _chip(context, warehouseTypeLabels[type] ?? type),
      ]),
    );
  }

  Widget _chip(BuildContext context, String label) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: p.primaryTint, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.primaryInk)),
    );
  }

  Widget _kpiCard(BuildContext context, String label, String value) {
    final p = context.palette;
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.ink3)),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.onSurface),
        ),
      ]),
    );
  }

  Widget _stockOpsCard(BuildContext context, WarehouseDetailState state) {
    final p = context.palette;
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Stok İşlemleri', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.onSurface)),
        const SizedBox(height: 11),
        Row(children: [
          Expanded(
            child: _opButton(
              context,
              icon: Icons.arrow_downward,
              label: 'Giriş',
              primary: true,
              onTap: () => _stockOp(context, state.names),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _opButton(
              context,
              icon: Icons.arrow_upward,
              label: 'Çıkış',
              primary: false,
              onTap: () => _stockOp(context, state.names),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _opButton(BuildContext context, {required IconData icon, required String label, required bool primary, required VoidCallback onTap}) {
    final p = context.palette;
    return Material(
      color: primary ? p.primary : p.accentBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: primary
              ? null
              : BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: p.accent)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: primary ? Colors.white : p.accentInk),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: primary ? Colors.white : p.accentInk)),
          ]),
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String t) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(t, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.onSurface)),
    );
  }

  Widget _infoCard(BuildContext context, Map<String, dynamic> w, String type, String city) {
    final p = context.palette;
    final rows = <(String, String)>[
      ('Depo türü', warehouseTypeLabels[type] ?? type),
      ('Şehir', city),
      ('Adres', (w['address'] ?? '').toString()),
      ('Telefon', (w['phone'] ?? '').toString()),
      ('Plaka', (w['vehicle_plate'] ?? '').toString()),
    ].where((r) => r.$2.trim().isNotEmpty).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('DEPO BİLGİLERİ',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: p.ink3)),
        const SizedBox(height: 12),
        for (int i = 0; i < rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: i == rows.length - 1
                ? null
                : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
            child: Row(children: [
              Text(rows[i].$1, style: TextStyle(fontSize: 13.5, color: p.ink3)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  rows[i].$2,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.onSurface),
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _stocksCard(BuildContext context, WarehouseDetailState state) {
    final p = context.palette;
    if (state.stocks.isEmpty) {
      return Container(
        decoration: _cardDeco(context),
        padding: const EdgeInsets.all(18),
        child: Center(child: Text('Stok yok', style: TextStyle(fontSize: 13.5, color: p.ink3))),
      );
    }
    return Container(
      decoration: _cardDeco(context),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (int i = 0; i < state.stocks.length; i++)
          _stockRow(context, state, state.stocks[i], last: i == state.stocks.length - 1),
      ]),
    );
  }

  Widget _stockRow(BuildContext context, WarehouseDetailState state, Map<String, dynamic> s, {required bool last}) {
    final p = context.palette;
    final name = state.names[(s['product_id'] ?? '').toString()] ?? 'Ürün';
    final available = s['available_quantity'] ?? s['quantity'];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: p.primaryTint, borderRadius: BorderRadius.circular(11)),
          child: Icon(Icons.inventory_2_outlined, size: 16, color: p.primaryInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.onSurface),
            ),
            const SizedBox(height: 2),
            Text(
              'Mevcut: ${qty(available)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: p.ink3),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        Text(qty(s['quantity']), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
    );
  }
}
