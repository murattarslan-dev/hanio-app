import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../data/order_repository.dart';
import '../logic/order_detail_cubit.dart';
import 'orders_list_page.dart' show orderStatusLabels, paymentLabels, paymentColors;
import 'widgets/deliver_dialog.dart';

const _instLabels = {'pending': 'Bekliyor', 'partial': 'Kismi', 'paid': 'Odendi'};

class OrderDetailPage extends StatelessWidget {
  const OrderDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OrderDetailCubit(OrderRepository(), id),
      child: _DetailView(id: id),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu siparis ve kalemleri/taksitleri silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<OrderDetailCubit>().remove();
    if (!context.mounted) return;
    if (err == null) {
      context.go('/m/orders');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _setStatus(BuildContext context, String s) async {
    final err = await context.read<OrderDetailCubit>().setStatus(s);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _deliver(BuildContext context, Map<String, dynamic> order) async {
    final cubit = context.read<OrderDetailCubit>();
    final repo = OrderRepository();
    Map<String, String> warehouses = const {};
    try {
      warehouses = await repo.warehouseNames();
    } catch (_) {}
    if (!context.mounted) return;
    final items = ((order['items'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final lines = await showDialog<List<Map<String, dynamic>>>(
      context: context,
      builder: (_) => DeliverDialog(items: items, warehouses: warehouses),
    );
    if (lines == null) return;
    final err = await cubit.deliver(lines);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? 'Teslimat kaydedildi, stok guncellendi')));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrderDetailCubit, OrderDetailState>(
      builder: (context, state) {
        final loaded = state.status == OrderDetailStatus.loaded;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Siparis'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/orders')),
            actions: loaded
                ? [IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context))]
                : null,
          ),
          body: switch (state.status) {
            OrderDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            OrderDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            OrderDetailStatus.loaded => _body(context, state),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, OrderDetailState state) {
    final o = state.order;
    final scheme = Theme.of(context).colorScheme;
    final cur = (o['currency'] ?? '').toString();
    final ps = (o['payment_status'] ?? '').toString();
    final items = (o['items'] as List?) ?? const [];
    final insts = (o['installments'] as List?) ?? const [];

    Widget totalRow(String label, dynamic value, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(label, style: TextStyle(color: bold ? null : scheme.outline)),
            Text(money(value, currency: cur),
                style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
          ]),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(state.customerName.isEmpty ? 'Siparis' : state.customerName,
            style: Theme.of(context).textTheme.titleLarge),
        if ((o['code'] ?? '').toString().isNotEmpty)
          Text(o['code'].toString(), style: TextStyle(color: scheme.outline)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Chip(label: Text(orderStatusLabels[(o['status'] ?? '').toString()] ?? (o['status'] ?? '').toString())),
          Chip(
            label: Text(paymentLabels[ps] ?? ps),
            backgroundColor: (paymentColors[ps] ?? scheme.outline).withValues(alpha: 0.12),
            side: BorderSide.none,
          ),
          Chip(label: Text('Teslim: ${o['delivery_status'] ?? ''}')),
        ]),
        const SizedBox(height: 8),
        Text('Tarih: ${(o['order_date'] ?? '').toString().split('T').first}',
            style: TextStyle(color: scheme.outline)),
        const SizedBox(height: 12),
        if ((o['delivery_status'] ?? '') != 'delivered' && items.isNotEmpty)
          FilledButton.tonalIcon(
            onPressed: () => _deliver(context, o),
            icon: const Icon(Icons.local_shipping_outlined),
            label: const Text('Teslim et (stok cikisi)'),
          ),
        const SizedBox(height: 16),

        // Kalemler
        Text('Kalemler (${items.length})', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final it in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((it['name_snapshot'] ?? 'Urun').toString()),
                  Text(
                    '${qty(it['quantity'])} x ${money(it['unit_price'], currency: cur)}'
                    '${(it['discount'] ?? 0) != 0 ? ' - ${money(it['discount'])}' : ''}'
                    '${(it['tax_rate'] ?? 0) != 0 ? '  ·  KDV %${qty(it['tax_rate'])}' : ''}',
                    style: TextStyle(fontSize: 12, color: scheme.outline),
                  ),
                  if ((it['delivered_quantity'] ?? 0) != 0)
                    Text('Teslim: ${qty(it['delivered_quantity'])} / ${qty(it['quantity'])}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF059669))),
                ]),
              ),
              Text(money(it['line_total'], currency: cur),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        const Divider(height: 24),

        // Toplamlar
        totalRow('Ara toplam', o['subtotal']),
        totalRow('KDV', o['tax_total']),
        totalRow('Genel toplam', o['grand_total'], bold: true),
        totalRow('Odenen', o['paid_amount']),
        totalRow('Kalan', o['remaining_amount']),
        const SizedBox(height: 16),

        // Taksitler
        if (insts.isNotEmpty) ...[
          Text('Taksitler (${insts.length})', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final t in insts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(radius: 14, child: Text('${t['seq'] ?? ''}')),
              title: Text('Vade: ${(t['due_date'] ?? '').toString().split('T').first}'),
              subtitle: Text(_instLabels[(t['status'] ?? '').toString()] ?? (t['status'] ?? '').toString()),
              trailing: Text(money(t['amount'], currency: cur),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 16),
        ],

        if ((o['notes'] ?? '').toString().isNotEmpty) ...[
          Text('Not', style: TextStyle(color: scheme.outline)),
          Text(o['notes'].toString()),
          const SizedBox(height: 16),
        ],

        // Durum degistir
        Text('Durum', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in orderStatusLabels.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: (o['status'] ?? '') == e.key,
              onSelected: (_) => (o['status'] ?? '') == e.key ? null : _setStatus(context, e.key),
            ),
        ]),
        const SizedBox(height: 24),
      ],
    );
  }
}
