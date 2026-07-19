import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../data/order_repository.dart';
import '../logic/order_detail_cubit.dart';
import 'order_summary_page.dart';
import 'orders_list_page.dart' show orderStatusLabels, paymentLabels, paymentColors, deliveryLabels;
import 'widgets/deliver_dialog.dart';

const _red = Color(0xFFDC2626);
const _green = Color(0xFF059669);
const _blue = Color(0xFF2563EB);
const _instLabels = {'pending': 'Bekliyor', 'partial': 'Kısmi', 'paid': 'Ödendi', 'overdue': 'Gecikmiş'};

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
        content: const Text('Bu sipariş ve kalemleri/taksitleri silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
    final purchase = (order['direction'] ?? '') == 'purchase';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ?? (purchase ? 'Teslim alındı, stok girişi yapıldı' : 'Teslim edildi, stok çıkışı yapıldı'))));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrderDetailCubit, OrderDetailState>(
      builder: (context, state) {
        final loaded = state.status == OrderDetailStatus.loaded;
        final purchase = loaded && (state.order['direction'] ?? '') == 'purchase';
        final actions = loaded
            ? [
                IconButton(
                  tooltip: 'Özet PDF',
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: () => _openSummary(context, state.order),
                ),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context)),
              ]
            : <Widget>[];
        final title = purchase ? 'Alış siparişi' : 'Sipariş';
        final body = switch (state.status) {
          OrderDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          OrderDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          OrderDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/orders')),
                const SizedBox(width: 6),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          appBar: AppBar(title: Text(title), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/orders')), actions: actions),
          body: body,
        );
      },
    );
  }

  void _openSummary(BuildContext context, Map<String, dynamic> order) {
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) => OrderSummaryPage(order: order),
    ));
  }

  Widget _content(BuildContext context, OrderDetailState state) {
    final wide = isWide(context);
    final o = state.order;
    final cur = (o['currency'] ?? '').toString();
    final fx = (o['fx_rate_to_try'] is num) ? (o['fx_rate_to_try'] as num).toDouble() : 1.0;
    final purchase = (o['direction'] ?? '') == 'purchase';
    final ps = (o['payment_status'] ?? '').toString();
    final ds = (o['delivery_status'] ?? '').toString();
    final st = (o['status'] ?? '').toString();
    final items = (o['items'] as List?) ?? const [];
    final insts = (o['installments'] as List?) ?? const [];
    final grand = (o['grand_total'] is num) ? (o['grand_total'] as num).toDouble() : 0.0;

    final head = Row(children: [
      CircleAvatar(radius: 26, backgroundColor: (purchase ? _blue : _green).withValues(alpha: .15), child: Icon(purchase ? Icons.shopping_cart_outlined : Icons.sell_outlined, color: purchase ? _blue : _green, size: 24)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(state.customerName.isEmpty ? (purchase ? 'Alış' : 'Satış') : state.customerName, style: Theme.of(context).textTheme.titleLarge),
        if ((o['code'] ?? '').toString().isNotEmpty) Text(o['code'].toString(), style: TextStyle(color: Theme.of(context).colorScheme.outline)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, children: [
          _tag(purchase ? 'Alış' : 'Satış', purchase ? _blue : _green),
          _tag(orderStatusLabels[st] ?? st, const Color(0xFF6B7B75)),
          _tag(paymentLabels[ps] ?? ps, paymentColors[ps] ?? Theme.of(context).colorScheme.outline),
          _tag('Teslim: ${deliveryLabels[ds] ?? ds}', const Color(0xFF6B7B75)),
        ]),
      ])),
    ]);

    final kpi = Row(children: [
      _kpi(context, 'Genel toplam', money(o['grand_total'], currency: cur), Theme.of(context).colorScheme.onSurface),
      const SizedBox(width: 10),
      _kpi(context, 'Ödenen', money(o['paid_amount'], currency: cur), _green),
      const SizedBox(width: 10),
      _kpi(context, 'Kalan', money(o['remaining_amount'], currency: cur), _red),
    ]);

    final itemsCard = _card(context, title: 'Ürünler (${items.length})', child: Column(children: [
      for (final it in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((it['name_snapshot'] ?? 'Ürün').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                '${qty(it['quantity'])} x ${money(it['unit_price'], currency: cur)}'
                '${(it['discount'] ?? 0) != 0 ? ' - ${money(it['discount'])}' : ''}'
                '${(it['tax_rate'] ?? 0) != 0 ? '  ·  KDV %${qty(it['tax_rate'])}' : ''}',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
              ),
              if ((it['delivered_quantity'] ?? 0) != 0)
                Text('Teslim: ${qty(it['delivered_quantity'])} / ${qty(it['quantity'])}', style: const TextStyle(fontSize: 12, color: _green)),
            ])),
            Text(money(it['line_total'], currency: cur), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
      const Divider(height: 20),
      _totRow(context, 'Ara toplam', o['subtotal'], cur),
      _totRow(context, 'KDV', o['tax_total'], cur),
      _totRow(context, 'Genel toplam', o['grand_total'], cur, bold: true),
      if (cur != 'TRY' && fx > 0) Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('TRY karşılığı (kur $fx)', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
          Text(money(grand * fx), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
    ]));

    final instCard = insts.isEmpty ? null : _card(context, title: 'Ödeme takvimi (${insts.length})', child: Column(children: [
      for (final t in insts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            CircleAvatar(radius: 13, child: Text('${t['seq'] ?? ''}', style: const TextStyle(fontSize: 12))),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Vade: ${(t['due_date'] ?? '').toString().split('T').first}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text(_instLabels[(t['status'] ?? '').toString()] ?? (t['status'] ?? '').toString(), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
            ])),
            Text(money(t['amount'], currency: cur), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
    ]));

    final notesCard = (o['notes'] ?? '').toString().isEmpty ? null : _card(context, title: 'Not', child: Text(o['notes'].toString(), style: const TextStyle(height: 1.5)));

    // Yan panel: aksiyonlar
    final side = _card(context, title: 'İşlemler', child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Tarih: ${(o['order_date'] ?? '').toString().split('T').first}', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
      const SizedBox(height: 12),
      if (ds != 'delivered' && items.isNotEmpty)
        FilledButton.tonalIcon(
          onPressed: () => _deliver(context, o),
          icon: Icon(purchase ? Icons.call_received : Icons.local_shipping_outlined),
          label: Text(purchase ? 'Teslim al (stok +)' : 'Teslim et (stok -)'),
        ),
      const SizedBox(height: 14),
      Text('Durum', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.outline)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in orderStatusLabels.entries)
          ChoiceChip(label: Text(e.value), selected: st == e.key, onSelected: (_) => st == e.key ? null : _setStatus(context, e.key)),
      ]),
    ]));

    final mainCol = <Widget>[itemsCard];
    if (instCard != null) mainCol.addAll([const SizedBox(height: 16), instCard]);
    if (notesCard != null) mainCol.addAll([const SizedBox(height: 16), notesCard]);

    final children = <Widget>[head, const SizedBox(height: 16), kpi, const SizedBox(height: 16)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: mainCol)),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: side),
      ]));
    } else {
      children.add(side);
      children.add(const SizedBox(height: 16));
      children.addAll(mainCol);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: children)))],
    );
  }

  Widget _totRow(BuildContext context, String label, dynamic value, String cur, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: TextStyle(color: bold ? null : Theme.of(context).colorScheme.outline)),
          Text(money(value, currency: cur), style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
        ]),
      );

  Widget _kpi(BuildContext context, String l, String v, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.outline, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c, letterSpacing: -.4))),
          ]),
        ),
      );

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

  Widget _tag(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
      );
}
