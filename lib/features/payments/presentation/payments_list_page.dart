import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../logic/payment_list_cubit.dart';

const paymentMethodLabels = {
  'cash': 'Nakit',
  'transfer': 'Havale/EFT',
  'card': 'Kart',
  'check': 'Cek/Senet',
};

const paymentMethodIcons = {
  'cash': Icons.payments_outlined,
  'transfer': Icons.account_balance_outlined,
  'card': Icons.credit_card_outlined,
  'check': Icons.receipt_outlined,
};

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

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tahsilat'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
        actions: [
          IconButton(
            tooltip: 'Kasalar',
            icon: const Icon(Icons.account_balance_wallet_outlined),
            onPressed: () => context.go('/cash-accounts'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: const _List(),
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
          Text('Tahsilat', style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () => context.go('/cash-accounts'),
            icon: const Icon(Icons.account_balance_wallet_outlined),
            label: const Text('Kasalar'),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () => _openCreate(context),
            icon: const Icon(Icons.add),
            label: const Text('Yeni tahsilat'),
          ),
        ]),
      ),
      const Expanded(child: _List()),
    ]);
  }
}

class _List extends StatelessWidget {
  const _List();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, state) {
        switch (state.status) {
          case PaymentListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case PaymentListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<PaymentListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case PaymentListStatus.loaded:
            if (state.items.isEmpty) {
              return Center(
                  child: Text('Tahsilat yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<PaymentListCubit>().load(),
              child: ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final m = state.items[i];
                  final method = (m['method'] ?? '').toString();
                  final cust = state.names[(m['customer_id'] ?? '').toString()] ?? '';
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFD97706).withValues(alpha: 0.15),
                      child: Icon(paymentMethodIcons[method] ?? Icons.payments_outlined,
                          color: const Color(0xFFD97706), size: 20),
                    ),
                    title: Text(cust.isEmpty ? (paymentMethodLabels[method] ?? method) : cust),
                    subtitle: Text([
                      paymentMethodLabels[method] ?? method,
                      (m['received_at'] ?? '').toString().split('T').first,
                      if ((m['reference_no'] ?? '').toString().isNotEmpty) m['reference_no'],
                    ].where((e) => (e ?? '').toString().isNotEmpty).join('  ·  ')),
                    trailing: Text(money(m['amount'], currency: (m['currency'] ?? '').toString()),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF059669))),
                    onTap: () => context.go('/m/payments/${m['id']}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
