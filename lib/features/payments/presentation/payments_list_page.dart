import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../logic/payment_list_cubit.dart';

const paymentMethodLabels = {'cash': 'Nakit', 'transfer': 'Havale/EFT', 'card': 'Kart', 'check': 'Çek/Senet'};
const paymentMethodIcons = {
  'cash': Icons.payments_outlined,
  'transfer': Icons.account_balance_outlined,
  'card': Icons.credit_card_outlined,
  'check': Icons.receipt_outlined,
};
const _amber = Color(0xFFD97706);
const _green = Color(0xFF059669);

class PaymentsListPage extends StatelessWidget {
  const PaymentsListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentListCubit(PaymentRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cubit = context.read<PaymentListCubit>();
  final created = await context.push<bool>('/m/payments/new');
  if (created == true) cubit.load();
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
          Text('Tahsilat', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<PaymentListCubit, PaymentListState>(builder: (_, s) => Text('· ${s.total} kayıt', style: TextStyle(color: scheme.outline, fontSize: 12))),
          const Spacer(),
          OutlinedButton.icon(onPressed: () => context.go('/cash-accounts'), icon: const Icon(Icons.account_balance_wallet_outlined), label: const Text('Kasalar')),
          const SizedBox(width: 12),
          FilledButton.icon(onPressed: () => _openCreate(context), icon: const Icon(Icons.add), label: const Text('Yeni tahsilat')),
        ]),
      ),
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
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, state) {
        if (state.status == PaymentListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == PaymentListStatus.error) return _errBox(context, state.error);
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
                child: Row(children: [head('MÜŞTERİ', 4), head('YÖNTEM', 2), head('TARİH', 2), head('REFERANS', 2), head('TUTAR', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Tahsilat yok', style: TextStyle(color: scheme.outline)))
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
    final method = (m['method'] ?? '').toString();
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '—';
    return InkWell(
      onTap: () => context.go('/m/payments/${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 4, child: Row(children: [
            CircleAvatar(radius: 16, backgroundColor: _amber.withValues(alpha: .14), child: Icon(paymentMethodIcons[method] ?? Icons.payments_outlined, color: _amber, size: 18)),
            const SizedBox(width: 10),
            Flexible(child: Text(cust, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
          ])),
          Expanded(flex: 2, child: Text(paymentMethodLabels[method] ?? method, style: const TextStyle(fontSize: 13))),
          Expanded(flex: 2, child: Text((m['received_at'] ?? '').toString().split('T').first, style: TextStyle(fontSize: 12.5, color: scheme.outline))),
          Expanded(flex: 2, child: Text((m['reference_no'] ?? '—').toString(), style: TextStyle(fontSize: 12.5, color: scheme.outline))),
          Expanded(flex: 2, child: Text(money(m['amount'], currency: (m['currency'] ?? '').toString()), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, color: _green))),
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
      appBar: AppBar(
        title: const Text('Tahsilat'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [IconButton(tooltip: 'Kasalar', icon: const Icon(Icons.account_balance_wallet_outlined), onPressed: () => context.go('/cash-accounts'))],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => _openCreate(context), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(compact: true),
      body: const _Cards(),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, state) {
        if (state.status == PaymentListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == PaymentListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Tahsilat yok', style: TextStyle(color: scheme.outline)));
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
    final method = (m['method'] ?? '').toString();
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/payments/${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Row(children: [
              CircleAvatar(radius: 22, backgroundColor: _amber.withValues(alpha: .14), child: Icon(paymentMethodIcons[method] ?? Icons.payments_outlined, color: _amber, size: 22)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cust.isEmpty ? (paymentMethodLabels[method] ?? method) : cust, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text('${paymentMethodLabels[method] ?? method} · ${(m['received_at'] ?? '').toString().split('T').first}', style: TextStyle(fontSize: 12, color: scheme.outline)),
              ])),
              Text(money(m['amount'], currency: (m['currency'] ?? '').toString()), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: _green)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- shared

Widget _errBox(BuildContext context, String? err) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err ?? 'Hata'),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => context.read<PaymentListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager({required this.compact});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<PaymentListCubit>();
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
