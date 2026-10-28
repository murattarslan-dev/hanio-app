import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/utils/format.dart';
import '../data/order_repository.dart';
import '../logic/order_list_cubit.dart';
import '../logic/order_payability.dart';
import '../orders_module.dart';
import 'widgets/order_filter_sheet.dart';

const orderStatusLabels = {
  'draft': 'Taslak',
  'confirmed': 'Onaylandı',
  'delivered': 'Teslim',
  'cancelled': 'İptal'
};
const paymentLabels = {
  'unpaid': 'Ödenmedi',
  'partial': 'Kısmi',
  'paid': 'Ödendi'
};
const deliveryLabels = {
  'pending': 'Bekliyor',
  'partial': 'Kısmi',
  'delivered': 'Teslim'
};

class OrdersListPage extends StatelessWidget {
  const OrdersListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OrderListCubit(OrderRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<OrderListCubit>().load(),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cubit = context.read<OrderListCubit>();
  final created = await context.pushNewOrder();
  if (created == true) cubit.load();
}

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<OrderListCubit>();
  final result = await showOrderFilter(context,
      current: cubit.state.filter, customers: cubit.state.names);
  if (result != null) cubit.applyFilter(result);
}

// -------------------------------------------------------- palette helpers

/// Durum çipi renk varyantı (bg, fg).
(Color, Color) _statusVariant(AppPalette p, String st) {
  switch (st) {
    case 'confirmed':
    case 'delivered':
      return (p.primaryTint, p.primaryInk);
    case 'cancelled':
      return (p.dangerBg, p.danger);
    default: // draft / bilinmeyen
      return (p.surfaceAlt, p.ink2);
  }
}

/// Ödeme durumu çipi renk varyantı (bg, fg).
(Color, Color) _payVariant(AppPalette p, String ps) {
  switch (ps) {
    case 'paid':
      return (p.primaryTint, p.primaryInk);
    case 'partial':
      return (p.accentBg, p.accentInk);
    case 'unpaid':
      return (p.dangerBg, p.danger);
    default:
      return (p.surfaceAlt, p.ink2);
  }
}

Widget _chip(String text, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
    );

class _Filters extends StatelessWidget {
  const _Filters();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = context.select((OrderListCubit c) => c.state.filter);
    final s = f.status, ps = f.paymentStatus;
    final cubit = context.read<OrderListCubit>();
    final adv = <Widget>[];
    void chip(String label, VoidCallback onClear) => adv.addAll([
          const SizedBox(width: 8),
          InputChip(
              label: Text(label),
              onDeleted: onClear,
              visualDensity: VisualDensity.compact)
        ]);
    if (f.deliveryStatus.isNotEmpty) {
      chip('Teslim: ${deliveryLabels[f.deliveryStatus] ?? f.deliveryStatus}',
          () => cubit.applyFilter(f.copyWith(deliveryStatus: '')));
    }
    if (f.customerId != null) {
      chip(cubit.state.names[f.customerId] ?? 'Müşteri',
          () => cubit.applyFilter(f.copyWith(customerId: null)));
    }
    if (f.dateFrom != null) {
      chip('≥ ${f.dateFrom}',
          () => cubit.applyFilter(f.copyWith(dateFrom: null)));
    }
    if (f.dateTo != null) {
      chip('≤ ${f.dateTo}', () => cubit.applyFilter(f.copyWith(dateTo: null)));
    }
    if (f.minTotal != null) {
      chip('≥ ${f.minTotal!.toStringAsFixed(0)}',
          () => cubit.applyFilter(f.copyWith(minTotal: null)));
    }
    if (f.maxTotal != null) {
      chip('≤ ${f.maxTotal!.toStringAsFixed(0)}',
          () => cubit.applyFilter(f.copyWith(maxTotal: null)));
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        OutlinedButton.icon(
            onPressed: () => _openFilter(context),
            icon: Badge(
                isLabelVisible: f.advancedCount > 0,
                label: Text('${f.advancedCount}'),
                child: const Icon(Icons.tune, size: 18)),
            label: const Text('Filtre')),
        const SizedBox(width: 10),
        Container(width: 1, height: 24, color: p.line2),
        const SizedBox(width: 10),
        ChoiceChip(
            label: const Text('Tümü'),
            selected: s.isEmpty && ps.isEmpty,
            onSelected: (_) {
              cubit.setStatus('');
              cubit.setPayment('');
            }),
        const SizedBox(width: 8),
        for (final e in orderStatusLabels.entries) ...[
          ChoiceChip(
              label: Text(e.value),
              selected: s == e.key,
              onSelected: (_) => cubit.setStatus(s == e.key ? '' : e.key)),
          const SizedBox(width: 8),
        ],
        Container(width: 1, height: 24, color: p.line2),
        for (final e in paymentLabels.entries) ...[
          const SizedBox(width: 8),
          ChoiceChip(
              label: Text(e.value),
              selected: ps == e.key,
              onSelected: (_) => cubit.setPayment(ps == e.key ? '' : e.key)),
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
    final p = context.palette;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Text('Siparişler',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
          const SizedBox(width: 6),
          BlocBuilder<OrderListCubit, OrderListState>(
              builder: (_, s) => Text('· ${s.total} sipariş',
                  style: TextStyle(color: p.ink3, fontSize: 12))),
          const Spacer(),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: const Text('Yeni sipariş')),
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
    final p = context.palette;
    return BlocBuilder<OrderListCubit, OrderListState>(
      builder: (context, state) {
        if (state.status == OrderListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == OrderListStatus.error) {
          return _errBox(context, state.error);
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
            flex: flex,
            child: Text(t,
                textAlign: r ? TextAlign.right : TextAlign.left,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: p.ink3,
                    letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line),
                boxShadow: p.shadowSm),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: p.surfaceAlt,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  head('MÜŞTERİ / KOD', 4),
                  head('TARİH', 2),
                  head('DURUM', 2),
                  head('ÖDEME', 2),
                  head('TUTAR', 2, r: true),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(
                        child: Text('Sipariş yok',
                            style: TextStyle(color: p.ink3)))
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: p.line),
                        itemBuilder: (_, i) =>
                            _row(context, state.items[i], state.names)),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(
      BuildContext context, Map<String, dynamic> m, Map<String, String> names) {
    final p = context.palette;
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '';
    final code = (m['code'] ?? '').toString();
    final ps = (m['payment_status'] ?? '').toString();
    final st = (m['status'] ?? '').toString();
    final sv = _statusVariant(p, st);
    final pv = _payVariant(p, ps);
    return InkWell(
      onTap: () => context.goOrderDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 4,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        cust.isEmpty ? (code.isEmpty ? 'Sipariş' : code) : cust,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: p.onSurface)),
                    if (code.isNotEmpty && cust.isNotEmpty)
                      Text(code,
                          style: TextStyle(fontSize: 11.5, color: p.ink3)),
                  ])),
          Expanded(
              flex: 2,
              child: Text((m['order_date'] ?? '').toString().split('T').first,
                  style: TextStyle(fontSize: 12.5, color: p.ink3))),
          Expanded(
              flex: 2,
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: _chip(orderStatusLabels[st] ?? st, sv.$1, sv.$2))),
          // Taslak teklif ve iptal siparis borc degildir: odeme durumu gosterilmez.
          Expanded(
              flex: 2,
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: !orderOwesPayment(st)
                      ? Text('—', style: TextStyle(color: p.ink3))
                      : _chip(paymentLabels[ps] ?? ps, pv.$1, pv.$2))),
          Expanded(
              flex: 2,
              child: Text(
                  money(m['grand_total'],
                      currency: (m['currency'] ?? '').toString()),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: p.onSurface))),
          SizedBox(
              width: 34,
              child: Icon(Icons.chevron_right, size: 18, color: p.ink3)),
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
      backgroundColor: Colors.transparent,
      body: ShellAppBarActions(
        actions: () => [ShellAddAction(onPressed: () => _openCreate(context))],
        child: const Column(children: [_Filters(), Expanded(child: _Cards())]),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<OrderListCubit, OrderListState>(
      builder: (context, state) {
        if (state.status == OrderListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == OrderListStatus.error) {
          return _errBox(context, state.error);
        }
        if (state.items.isEmpty) {
          return Center(
              child: Text('Sipariş yok', style: TextStyle(color: p.ink3)));
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 116),
          itemCount: state.items.length + 1,
          // Son oge: sayfalayici (sabit alt cubuk degil; hub'in altinda kalmaz).
          itemBuilder: (_, i) => i == state.items.length
              ? const _Pager(compact: true)
              : _card(context, state.items[i], state.names),
        );
      },
    );
  }

  Widget _card(
      BuildContext context, Map<String, dynamic> m, Map<String, String> names) {
    final p = context.palette;
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '';
    final code = (m['code'] ?? '').toString();
    final ps = (m['payment_status'] ?? '').toString();
    final st = (m['status'] ?? '').toString();
    final cur = (m['currency'] ?? '').toString();
    final date = (m['order_date'] ?? '').toString().split('T').first;
    final sub =
        [if (code.isNotEmpty) code, if (date.isNotEmpty) date].join(' · ');
    final sv = _statusVariant(p, st);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.goOrderDetail('${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
              boxShadow: p.shadowSm,
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          cust.isEmpty
                              ? (code.isEmpty ? 'Sipariş' : code)
                              : cust,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: p.onSurface)),
                      const SizedBox(height: 2),
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.ink3)),
                    ])),
                const SizedBox(width: 10),
                _chip(orderStatusLabels[st] ?? st, sv.$1, sv.$2),
              ]),
              const SizedBox(height: 11),
              Container(
                padding: const EdgeInsets.only(top: 11),
                decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: p.line))),
                child: Row(children: [
                  if (!orderOwesPayment(st)) ...[
                    // Taslak teklif ve iptal siparis borc degildir: odenecek yok.
                    _amountCol(
                        p,
                        st == 'draft' ? 'Teklif tutarı' : 'Tutar',
                        money(m['grand_total'], currency: cur),
                        st == 'draft' ? p.onSurface : p.ink3),
                    _amountCol(
                        p, 'Ödeme', orderNoPaymentNote(st) ?? '', p.ink3),
                  ] else ...[
                    _amountCol(p, 'Fatura',
                        money(m['grand_total'], currency: cur), p.onSurface),
                    _amountCol(p, 'Ödenen',
                        money(m['paid_amount'], currency: cur), p.primaryInk),
                    _amountCol(
                        p,
                        'Ödenecek',
                        money(m['remaining_amount'], currency: cur),
                        ps == 'paid' ? p.ink2 : p.danger),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- shared

Widget _amountCol(AppPalette p, String label, String value, Color valueColor) =>
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w600, color: p.ink3)),
        const SizedBox(height: 1),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: valueColor)),
      ]),
    );

Widget _errBox(BuildContext context, String? err) {
  final p = context.palette;
  return Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.error_outline, color: p.danger, size: 32),
      const SizedBox(height: 8),
      Text(err ?? 'Hata', style: TextStyle(color: p.onSurface)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<OrderListCubit>().load(),
          child: const Text('Tekrar dene')),
    ]),
  );
}

/// Mobilde liste sonunda kart (inline), geniste tablo altinda serit.
class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrderListCubit, OrderListState>(
      builder: (context, s) => HanioPager(
        page: s.page,
        pageSize: s.pageSize,
        total: s.total,
        inline: compact,
        onPage: context.read<OrderListCubit>().setPage,
      ),
    );
  }
}
