import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../data/order_repository.dart';
import '../logic/order_list_cubit.dart';
import 'widgets/order_filter_sheet.dart';

const deliveryLabels = {'pending': 'Bekliyor', 'partial': 'Kısmi', 'delivered': 'Teslim'};

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<OrderListCubit>();
  final result = await showOrderFilter(context, current: cubit.state.filter, customers: cubit.state.names);
  if (result != null) cubit.applyFilter(result);
}

const orderStatusLabels = {
  'draft': 'Taslak',
  'confirmed': 'Onaylandi',
  'delivered': 'Teslim',
  'cancelled': 'Iptal',
};
const paymentLabels = {'unpaid': 'Odenmedi', 'partial': 'Kismi', 'paid': 'Odendi'};
const paymentColors = {
  'unpaid': Color(0xFFDC2626),
  'partial': Color(0xFFD97706),
  'paid': Color(0xFF059669),
};

class OrdersListPage extends StatelessWidget {
  const OrdersListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OrderListCubit(OrderRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cubit = context.read<OrderListCubit>();
  final created = await context.push<bool>('/m/orders/new');
  if (created == true) cubit.load();
}

class _Filters extends StatelessWidget {
  const _Filters();
  @override
  Widget build(BuildContext context) {
    final f = context.select((OrderListCubit c) => c.state.filter);
    final s = f.status;
    final p = f.paymentStatus;
    final cubit = context.read<OrderListCubit>();
    final adv = <Widget>[];
    void chip(String label, VoidCallback onClear) => adv.addAll([
          const SizedBox(width: 8),
          InputChip(label: Text(label), onDeleted: onClear, visualDensity: VisualDensity.compact),
        ]);
    if (f.deliveryStatus.isNotEmpty) chip('Teslim: ${deliveryLabels[f.deliveryStatus] ?? f.deliveryStatus}', () => cubit.applyFilter(f.copyWith(deliveryStatus: '')));
    if (f.customerId != null) chip(cubit.state.names[f.customerId] ?? 'Müşteri', () => cubit.applyFilter(f.copyWith(customerId: null)));
    if (f.dateFrom != null) chip('≥ ${f.dateFrom}', () => cubit.applyFilter(f.copyWith(dateFrom: null)));
    if (f.dateTo != null) chip('≤ ${f.dateTo}', () => cubit.applyFilter(f.copyWith(dateTo: null)));
    if (f.minTotal != null) chip('≥ ${f.minTotal!.toStringAsFixed(0)}', () => cubit.applyFilter(f.copyWith(minTotal: null)));
    if (f.maxTotal != null) chip('≤ ${f.maxTotal!.toStringAsFixed(0)}', () => cubit.applyFilter(f.copyWith(maxTotal: null)));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        OutlinedButton.icon(
          onPressed: () => _openFilter(context),
          icon: Badge(
            isLabelVisible: f.advancedCount > 0,
            label: Text('${f.advancedCount}'),
            child: const Icon(Icons.tune, size: 18),
          ),
          label: const Text('Filtre'),
        ),
        const SizedBox(width: 10),
        Container(width: 1, height: 24, color: Theme.of(context).colorScheme.outlineVariant),
        const SizedBox(width: 10),
        ChoiceChip(
            label: const Text('Tumu'),
            selected: s.isEmpty && p.isEmpty,
            onSelected: (_) {
              cubit.setStatus('');
              cubit.setPayment('');
            }),
        const SizedBox(width: 8),
        for (final e in orderStatusLabels.entries) ...[
          ChoiceChip(
            label: Text(e.value),
            selected: s == e.key,
            onSelected: (_) => cubit.setStatus(s == e.key ? '' : e.key),
          ),
          const SizedBox(width: 8),
        ],
        Container(width: 1, height: 24, color: Theme.of(context).colorScheme.outlineVariant),
        for (final e in paymentLabels.entries) ...[
          const SizedBox(width: 8),
          ChoiceChip(
            label: Text(e.value),
            selected: p == e.key,
            onSelected: (_) => cubit.setPayment(p == e.key ? '' : e.key),
          ),
        ],
        ...adv,
      ]),
    );
  }
}

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Siparisler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: const Column(children: [_Filters(), Expanded(child: _List())]),
    );
  }
}

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(children: [
          Text('Siparisler', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          FilledButton.icon(
            onPressed: () => _openCreate(context),
            icon: const Icon(Icons.add),
            label: const Text('Yeni siparis'),
          ),
        ]),
      ),
      const _Filters(),
      const Expanded(child: _List()),
    ]);
  }
}

class _List extends StatelessWidget {
  const _List();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrderListCubit, OrderListState>(
      builder: (context, state) {
        switch (state.status) {
          case OrderListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case OrderListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<OrderListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case OrderListStatus.loaded:
            if (state.items.isEmpty) {
              return Center(
                  child: Text('Siparis yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<OrderListCubit>().load(),
              child: ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = state.items[i];
                  final ps = (m['payment_status'] ?? '').toString();
                  final pc = paymentColors[ps] ?? Theme.of(context).colorScheme.outline;
                  final cust = state.names[(m['customer_id'] ?? '').toString()] ?? '';
                  final code = (m['code'] ?? '').toString();
                  return ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.receipt_long_outlined, size: 20)),
                    title: Text(cust.isEmpty ? (code.isEmpty ? 'Siparis' : code) : cust),
                    subtitle: Text([
                      if (code.isNotEmpty) code,
                      orderStatusLabels[(m['status'] ?? '').toString()] ?? m['status'],
                      (m['order_date'] ?? '').toString().split('T').first,
                    ].where((e) => (e ?? '').toString().isNotEmpty).join('  ·  ')),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(money(m['grand_total'], currency: (m['currency'] ?? '').toString()),
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(paymentLabels[ps] ?? ps, style: TextStyle(fontSize: 12, color: pc)),
                      ],
                    ),
                    onTap: () => context.go('/m/orders/${m['id']}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
