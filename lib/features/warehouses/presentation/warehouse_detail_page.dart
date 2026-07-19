import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_detail_cubit.dart';
import 'warehouses_list_page.dart' show warehouseTypeLabels, warehouseIcon;
import 'widgets/stock_op_dialog.dart';

const _red = Color(0xFFDC2626);
const _typeColors = {
  'main': Color(0xFF0F6E56),
  'vehicle': Color(0xFF2563EB),
  'store': Color(0xFFD97706),
};

class WarehouseDetailPage extends StatelessWidget {
  const WarehouseDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WarehouseDetailCubit(WarehouseRepository(), id),
      child: _DetailView(id: id),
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu depo kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<WarehouseDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.go('/m/warehouses');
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
                IconButton(tooltip: 'Hareketler', icon: const Icon(Icons.receipt_long_outlined), onPressed: () => context.go('/stock-movements?warehouse_id=$id')),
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
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/warehouses')),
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
          appBar: AppBar(title: const Text('Depo'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/warehouses')), actions: actions),
          body: body,
        );
      },
    );
  }

  Widget _content(BuildContext context, WarehouseDetailState state) {
    final wide = isWide(context);
    final w = state.warehouse;
    final type = (w['type'] ?? '').toString();
    final color = _typeColors[type] ?? Theme.of(context).colorScheme.outline;

    final head = Row(children: [
      CircleAvatar(radius: 26, backgroundColor: color.withValues(alpha: .15), child: Icon(warehouseIcon(type), color: color, size: 26)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text((w['name'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        _tag(warehouseTypeLabels[type] ?? type, color),
      ])),
    ]);

    final infoCard = _infoCard(context, 'Bilgiler', [
      ('Şehir', w['city']),
      ('Adres', w['address']),
      ('Telefon', w['phone']),
      ('Plaka', w['vehicle_plate']),
    ]);

    final stocksCard = _card(context, title: 'Stoklar (${state.stocks.length})', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (state.stocks.isEmpty)
        Text('Stok yok', style: TextStyle(color: Theme.of(context).colorScheme.outline))
      else
        for (final s in state.stocks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(children: [
              Icon(Icons.inventory_2_outlined, size: 18, color: Theme.of(context).colorScheme.outline),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(state.names[(s['product_id'] ?? '').toString()] ?? 'Ürün', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                Text('Mevcut: ${qty(s['available_quantity'] ?? s['quantity'])}', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
              ])),
              Text(qty(s['quantity']), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => _stockOp(context, state.names), icon: const Icon(Icons.swap_horiz, size: 18), label: const Text('Stok işlemi'))),
    ]));

    final children = <Widget>[head, const SizedBox(height: 16)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: stocksCard),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: infoCard),
      ]));
    } else {
      children.addAll([infoCard, const SizedBox(height: 16), stocksCard]);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: children)))],
    );
  }

  Widget _card(BuildContext context, {required String title, required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }

  Widget _infoCard(BuildContext context, String title, List<(String, dynamic)> rows) {
    final scheme = Theme.of(context).colorScheme;
    final visible = rows.where((r) => (r.$2 ?? '').toString().isNotEmpty).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return _card(context, title: title, child: Column(children: [
      for (final r in visible)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 90, child: Text(r.$1, style: TextStyle(color: scheme.outline, fontSize: 13))),
            Expanded(child: Text(r.$2.toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
        ),
    ]));
  }

  Widget _tag(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
      );
}
