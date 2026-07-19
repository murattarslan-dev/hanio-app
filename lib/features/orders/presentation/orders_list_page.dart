import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../data/order_repository.dart';
import '../logic/order_list_cubit.dart';
import 'widgets/order_filter_sheet.dart';

const orderStatusLabels = {'draft': 'Taslak', 'confirmed': 'Onaylandı', 'delivered': 'Teslim', 'cancelled': 'İptal'};
const paymentLabels = {'unpaid': 'Ödenmedi', 'partial': 'Kısmi', 'paid': 'Ödendi'};
const paymentColors = {'unpaid': Color(0xFFDC2626), 'partial': Color(0xFFD97706), 'paid': Color(0xFF059669)};
const deliveryLabels = {'pending': 'Bekliyor', 'partial': 'Kısmi', 'delivered': 'Teslim'};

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

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<OrderListCubit>();
  final result = await showOrderFilter(context, current: cubit.state.filter, customers: cubit.state.names);
  if (result != null) cubit.applyFilter(result);
}

class _Filters extends StatelessWidget {
  const _Filters();
  @override
  Widget build(BuildContext context) {
    final f = context.select((OrderListCubit c) => c.state.filter);
    final s = f.status, p = f.paymentStatus;
    final cubit = context.read<OrderListCubit>();
    final adv = <Widget>[];
    void chip(String label, VoidCallback onClear) => adv.addAll([const SizedBox(width: 8), InputChip(label: Text(label), onDeleted: onClear, visualDensity: VisualDensity.compact)]);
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
        OutlinedButton.icon(onPressed: () => _openFilter(context), icon: Badge(isLabelVisible: f.advancedCount > 0, label: Text('${f.advancedCount}'), child: const Icon(Icons.tune, size: 18)), label: const Text('Filtre')),
        const SizedBox(width: 10),
        Container(width: 1, height: 24, color: Theme.of(context).colorScheme.outlineVariant),
        const SizedBox(width: 10),
        ChoiceChip(label: const Text('Tümü'), selected: s.isEmpty && p.isEmpty, onSelected: (_) { cubit.setStatus(''); cubit.setPayment(''); }),
        const SizedBox(width: 8),
        for (final e in orderStatusLabels.entries) ...[
          ChoiceChip(label: Text(e.value), selected: s == e.key, onSelected: (_) => cubit.setStatus(s == e.key ? '' : e.key)),
          const SizedBox(width: 8),
        ],
        Container(width: 1, height: 24, color: Theme.of(context).colorScheme.outlineVariant),
        for (final e in paymentLabels.entries) ...[
          const SizedBox(width: 8),
          ChoiceChip(label: Text(e.value), selected: p == e.key, onSelected: (_) => cubit.setPayment(p == e.key ? '' : e.key)),
        ],
        ...adv,
      ]),
    );
  }
}

// ------------------------------------------------------------- DESKTOP

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(children: [
          Text('Siparişler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<OrderListCubit, OrderListState>(builder: (_, s) => Text('· ${s.total} sipariş', style: TextStyle(color: scheme.outline, fontSize: 12))),
          const Spacer(),
          FilledButton.icon(onPressed: () => _openCreate(context), icon: const Icon(Icons.add), label: const Text('Yeni sipariş')),
        ]),
      ),
      const _Filters(),
      const Expanded(child: _Table()),
      const _Pager(compact: false),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<OrderListCubit, OrderListState>(
      builder: (context, state) {
        if (state.status == OrderListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == OrderListStatus.error) return _errBox(context, state.error);
        Widget head(String t, int flex, {bool r = false}) => Expanded(flex: flex, child: Text(t, textAlign: r ? TextAlign.right : TextAlign.left, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.outline, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: scheme.surfaceContainerHighest.withValues(alpha: .4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [head('MÜŞTERİ / KOD', 4), head('TARİH', 2), head('DURUM', 2), head('ÖDEME', 2), head('TUTAR', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Sipariş yok', style: TextStyle(color: scheme.outline)))
                    : ListView.separated(itemCount: state.items.length, separatorBuilder: (_, __) => Divider(height: 1, color: scheme.outlineVariant), itemBuilder: (_, i) => _row(context, state.items[i], state.names)),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m, Map<String, String> names) {
    final scheme = Theme.of(context).colorScheme;
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '';
    final code = (m['code'] ?? '').toString();
    final ps = (m['payment_status'] ?? '').toString();
    return InkWell(
      onTap: () => context.go('/m/orders/${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 4, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(cust.isEmpty ? (code.isEmpty ? 'Sipariş' : code) : cust, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (code.isNotEmpty && cust.isNotEmpty) Text(code, style: TextStyle(fontSize: 11.5, color: scheme.outline)),
          ])),
          Expanded(flex: 2, child: Text((m['order_date'] ?? '').toString().split('T').first, style: TextStyle(fontSize: 12.5, color: scheme.outline))),
          Expanded(flex: 2, child: _tag(orderStatusLabels[(m['status'] ?? '').toString()] ?? (m['status'] ?? '').toString(), const Color(0xFF6B7B75))),
          Expanded(flex: 2, child: _tag(paymentLabels[ps] ?? ps, paymentColors[ps] ?? scheme.outline)),
          Expanded(flex: 2, child: Text(money(m['grand_total'], currency: (m['currency'] ?? '').toString()), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
          SizedBox(width: 34, child: Icon(Icons.chevron_right, size: 18, color: scheme.outline)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- MOBILE

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Siparişler'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home'))),
      floatingActionButton: FloatingActionButton(onPressed: () => _openCreate(context), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(compact: true),
      body: Column(children: [const _Filters(), const Expanded(child: _Cards())]),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<OrderListCubit, OrderListState>(
      builder: (context, state) {
        if (state.status == OrderListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == OrderListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Sipariş yok', style: TextStyle(color: scheme.outline)));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
          itemCount: state.items.length,
          itemBuilder: (_, i) => _card(context, state.items[i], state.names),
        );
      },
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m, Map<String, String> names) {
    final scheme = Theme.of(context).colorScheme;
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '';
    final code = (m['code'] ?? '').toString();
    final ps = (m['payment_status'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/orders/${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Column(children: [
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(cust.isEmpty ? (code.isEmpty ? 'Sipariş' : code) : cust, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text('${code.isNotEmpty ? '$code · ' : ''}${(m['order_date'] ?? '').toString().split('T').first}', style: TextStyle(fontSize: 12, color: scheme.outline)),
                ])),
                Text(money(m['grand_total'], currency: (m['currency'] ?? '').toString()), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _tag(orderStatusLabels[(m['status'] ?? '').toString()] ?? (m['status'] ?? '').toString(), const Color(0xFF6B7B75)),
                const SizedBox(width: 6),
                _tag(paymentLabels[ps] ?? ps, paymentColors[ps] ?? scheme.outline),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- shared

Widget _tag(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
    );

Widget _errBox(BuildContext context, String? err) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err ?? 'Hata'),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => context.read<OrderListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<OrderListCubit, OrderListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<OrderListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget nav(IconData ic, bool on, VoidCallback cb) => IconButton(visualDensity: VisualDensity.compact, onPressed: on ? cb : null, icon: Icon(ic, size: 20));
        return Container(
          decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outlineVariant))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                Text('$from–$to / ${s.total}', style: TextStyle(fontSize: 12, color: scheme.outline)),
                const Spacer(),
                nav(Icons.chevron_left, s.page > 1, () => cubit.setPage(s.page - 1)),
                Text('${s.page} / ${s.totalPages}', style: const TextStyle(fontWeight: FontWeight.w600)),
                nav(Icons.chevron_right, s.page < s.totalPages, () => cubit.setPage(s.page + 1)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
