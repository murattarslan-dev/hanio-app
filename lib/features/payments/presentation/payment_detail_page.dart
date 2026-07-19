import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../logic/payment_detail_cubit.dart';
import 'payments_list_page.dart' show paymentMethodLabels;

const _green = Color(0xFF059669);
const _red = Color(0xFFDC2626);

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
        final body = switch (state.status) {
          PaymentDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          PaymentDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          PaymentDetailStatus.loaded => _content(context, state),
        };
        final out = state.status == PaymentDetailStatus.loaded && (state.payment['direction'] ?? '') == 'out';
        final title = out ? 'Ödeme' : 'Tahsilat';
        if (isWide(context)) {
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/payments')),
                const SizedBox(width: 6),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          appBar: AppBar(title: Text(title), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/payments'))),
          body: body,
        );
      },
    );
  }

  Widget _content(BuildContext context, PaymentDetailState state) {
    final wide = isWide(context);
    final p = state.payment;
    final cur = (p['currency'] ?? '').toString();
    final out = (p['direction'] ?? '') == 'out';
    final color = out ? _red : _green;
    final fx = (p['fx_rate_to_try'] is num) ? (p['fx_rate_to_try'] as num).toDouble() : 1.0;
    final amount = (p['amount'] is num) ? (p['amount'] as num).toDouble() : 0.0;
    final allocs = (p['allocations'] as List?) ?? const [];

    final amountCard = _card(context, title: null, child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(out ? Icons.north_east : Icons.south_west, color: color, size: 20),
        const SizedBox(width: 6),
        Text(out ? 'Ödeme (çıkış)' : 'Tahsilat (giriş)', style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 8),
      Text(money(p['amount'], currency: cur), style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: color, fontWeight: FontWeight.w800)),
      if (cur != 'TRY' && fx > 0) Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text('TRY karşılığı: ${money(amount * fx)}  (kur $fx)', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
      ),
      const SizedBox(height: 4),
      Text(paymentMethodLabels[(p['method'] ?? '').toString()] ?? (p['method'] ?? '').toString(), style: TextStyle(color: Theme.of(context).colorScheme.outline)),
    ]));

    final infoCard = _infoCard(context, 'Bilgiler', [
      (out ? 'Tedarikçi' : 'Müşteri', state.customerName),
      ('Tarih', (p['received_at'] ?? '').toString().split('T').first),
      ('Durum', p['status']),
      ('Referans', p['reference_no']),
      ('Not', p['note']),
    ]);

    final allocCard = _card(context, title: 'Dağıtım (${allocs.length})', child: Column(children: [
      if (allocs.isEmpty)
        Align(alignment: Alignment.centerLeft, child: Text('Bir taksite dağıtılmadı (avans/serbest).', style: TextStyle(color: Theme.of(context).colorScheme.outline)))
      else
        for (final a in allocs)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(Icons.receipt_long_outlined, size: 18, color: Theme.of(context).colorScheme.outline),
              const SizedBox(width: 10),
              const Expanded(child: Text('Taksit ödemesi', style: TextStyle(fontSize: 13))),
              Text(money(a['amount'], currency: cur), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
    ]));

    final children = <Widget>[amountCard, const SizedBox(height: 16)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: infoCard),
        const SizedBox(width: 16),
        Expanded(child: allocCard),
      ]));
    } else {
      children.addAll([infoCard, const SizedBox(height: 16), allocCard]);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: Column(children: children)))],
    );
  }

  Widget _card(BuildContext context, {String? title, required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null) ...[
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
          const SizedBox(height: 10),
        ],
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
            SizedBox(width: 110, child: Text(r.$1, style: TextStyle(color: scheme.outline, fontSize: 13))),
            Expanded(child: Text(r.$2.toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          ]),
        ),
    ]));
  }
}
