import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/utils/format.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/warehouse_repository.dart';
import '../logic/warehouse_detail_cubit.dart';
import 'widgets/stock_op_dialog.dart';

const _typeLabels = {'main': 'Merkez', 'vehicle': 'Arac', 'store': 'Magaza'};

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
    await openCrudForm(
      context,
      config: cfg,
      initial: w,
      onSave: (b) async {
        try {
          await repo.update(id, b);
          return null;
        } catch (e) {
          return apiErrorMessage(e);
        }
      },
    );
    if (context.mounted) context.read<WarehouseDetailCubit>().load();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu depo kalici olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StockOpDialog(warehouseId: id, names: names),
    );
    if (ok == true && context.mounted) context.read<WarehouseDetailCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WarehouseDetailCubit, WarehouseDetailState>(
      builder: (context, state) {
        final loaded = state.status == WarehouseDetailStatus.loaded;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Depo'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/warehouses')),
            actions: loaded
                ? [
                    IconButton(
                        tooltip: 'Hareketler',
                        icon: const Icon(Icons.receipt_long_outlined),
                        onPressed: () => context.go('/stock-movements?warehouse_id=$id')),
                    IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(context, state.warehouse)),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
                  ]
                : null,
          ),
          body: switch (state.status) {
            WarehouseDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            WarehouseDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            WarehouseDetailStatus.loaded => _body(context, state),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, WarehouseDetailState state) {
    final w = state.warehouse;
    final scheme = Theme.of(context).colorScheme;
    final type = (w['type'] ?? '').toString();

    Widget infoRow(String label, dynamic value) {
      if ((value ?? '').toString().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: scheme.outline))),
          Expanded(child: Text(value.toString())),
        ]),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text((w['name'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Chip(label: Text(_typeLabels[type] ?? type)),
        const SizedBox(height: 12),
        infoRow('Sehir', w['city']),
        infoRow('Adres', w['address']),
        infoRow('Telefon', w['phone']),
        infoRow('Plaka', w['vehicle_plate']),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: Text('Stoklar (${state.stocks.length})',
                style: Theme.of(context).textTheme.titleSmall),
          ),
          TextButton.icon(
            onPressed: () => _stockOp(context, state.names),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Stok islemi'),
          ),
        ]),
        const SizedBox(height: 8),
        if (state.stocks.isEmpty)
          Text('Stok yok', style: TextStyle(color: scheme.outline))
        else
          for (final s in state.stocks)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(state.names[(s['product_id'] ?? '').toString()] ?? 'Urun'),
              subtitle: Text('Mevcut: ${qty(s['available_quantity'] ?? s['quantity'])}'),
              trailing: Text(qty(s['quantity']),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
        const SizedBox(height: 24),
      ],
    );
  }
}
