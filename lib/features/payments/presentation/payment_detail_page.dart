import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../logic/payment_detail_cubit.dart';
import 'payments_list_page.dart' show paymentMethodLabels;

class PaymentDetailPage extends StatelessWidget {
  const PaymentDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentDetailCubit(PaymentRepository(), id),
      child: _DetailView(id: id),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PaymentDetailCubit, PaymentDetailState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Tahsilat'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/payments')),
          ),
          body: switch (state.status) {
            PaymentDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            PaymentDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            PaymentDetailStatus.loaded => _body(context, state),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, PaymentDetailState state) {
    final p = state.payment;
    final scheme = Theme.of(context).colorScheme;
    final cur = (p['currency'] ?? '').toString();
    final allocs = (p['allocations'] as List?) ?? const [];

    Widget infoRow(String label, dynamic value) {
      if ((value ?? '').toString().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(label, style: TextStyle(color: scheme.outline))),
          Expanded(child: Text(value.toString())),
        ]),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Column(children: [
            Text(money(p['amount'], currency: cur),
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: const Color(0xFF059669), fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(paymentMethodLabels[(p['method'] ?? '').toString()] ?? (p['method'] ?? '').toString(),
                style: TextStyle(color: scheme.outline)),
          ]),
        ),
        const SizedBox(height: 16),
        infoRow('Musteri', state.customerName),
        infoRow('Tarih', (p['received_at'] ?? '').toString().split('T').first),
        infoRow('Durum', p['status']),
        infoRow('Referans', p['reference_no']),
        infoRow('Not', p['note']),
        const SizedBox(height: 16),
        if (allocs.isNotEmpty) ...[
          Text('Dagitim (${allocs.length})', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final a in allocs)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('Taksit odemesi'),
              trailing: Text(money(a['amount'], currency: cur),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
        ] else
          Text('Bu tahsilat bir taksite dagitilmadi (avans/serbest).',
              style: TextStyle(color: scheme.outline)),
        const SizedBox(height: 24),
      ],
    );
  }
}
