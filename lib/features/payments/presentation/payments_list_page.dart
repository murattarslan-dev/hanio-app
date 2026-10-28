import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../data/payment_repository.dart';
import '../logic/payment_list_cubit.dart';
import '../payments_module.dart';

/// Odeme yontemleri (API degerleri). Formdaki sira budur.
const paymentMethodLabels = {
  'cash': 'Nakit',
  'eft': 'Havale/EFT',
  'credit_card': 'Kart',
  'check': 'Çek',
  'promissory_note': 'Senet',
};
const paymentMethodIcons = {
  'cash': Icons.payments_outlined,
  'eft': Icons.account_balance_outlined,
  'credit_card': Icons.credit_card_outlined,
  'check': Icons.receipt_outlined,
  'promissory_note': Icons.description_outlined,
};

class PaymentsListPage extends StatelessWidget {
  const PaymentsListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentListCubit(PaymentRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<PaymentListCubit>().load(),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cubit = context.read<PaymentListCubit>();
  final created = await context.pushNewPayment();
  if (created == true) cubit.load();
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
          Text('Tahsilat',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: p.onSurface, fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          BlocBuilder<PaymentListCubit, PaymentListState>(
              builder: (_, s) => Text('· ${s.total} kayıt',
                  style: TextStyle(color: p.ink3, fontSize: 12))),
          const Spacer(),
          OutlinedButton.icon(
              onPressed: () => context.goChecks(),
              icon: const Icon(Icons.description_outlined),
              label: const Text('Çek/Senet')),
          const SizedBox(width: 8),
          OutlinedButton.icon(
              onPressed: () => context.goCashAccounts(),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Kasalar')),
          const SizedBox(width: 12),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: const Text('Yeni tahsilat')),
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
    final p = context.palette;
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, state) {
        if (state.status == PaymentListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == PaymentListStatus.error) {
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
                  head('MÜŞTERİ', 4),
                  head('YÖNTEM', 2),
                  head('TARİH', 2),
                  head('REFERANS', 2),
                  head('TUTAR', 2, r: true),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(
                        child: Text('Tahsilat yok',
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
    final method = (m['method'] ?? '').toString();
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '—';
    return InkWell(
      onTap: () => context.goPaymentDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 4,
              child: Row(children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                      color: p.accentBg,
                      borderRadius: BorderRadius.circular(10)),
                  alignment: Alignment.center,
                  child: Icon(
                      paymentMethodIcons[method] ?? Icons.payments_outlined,
                      color: p.accentInk,
                      size: 18),
                ),
                const SizedBox(width: 10),
                Flexible(
                    child: Text(cust,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: p.onSurface))),
              ])),
          Expanded(
              flex: 2,
              child: Text(paymentMethodLabels[method] ?? method,
                  style: TextStyle(fontSize: 13, color: p.ink2))),
          Expanded(
              flex: 2,
              child: Text((m['received_at'] ?? '').toString().split('T').first,
                  style: TextStyle(fontSize: 12.5, color: p.ink3))),
          Expanded(
              flex: 2,
              child: Text((m['reference_no'] ?? '—').toString(),
                  style: TextStyle(fontSize: 12.5, color: p.ink3))),
          Expanded(
              flex: 2,
              child: Text(
                  money(m['amount'],
                      currency: (m['currency'] ?? '').toString()),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: p.primaryInk))),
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
        child: Column(children: [
          PageActionBar(actions: [
            IconButton(
                tooltip: 'Çek/Senet Portföyü',
                icon: const Icon(Icons.description_outlined),
                onPressed: () => context.goChecks()),
            IconButton(
                tooltip: 'Kasalar',
                icon: const Icon(Icons.account_balance_wallet_outlined),
                onPressed: () => context.goCashAccounts()),
          ]),
          const Expanded(child: _Cards()),
        ]),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, state) {
        if (state.status == PaymentListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == PaymentListStatus.error) {
          return _errBox(context, state.error);
        }
        if (state.items.isEmpty) {
          return Center(
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.line2)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.payments_outlined, size: 28, color: p.ink3),
                const SizedBox(height: 10),
                Text('Tahsilat yok',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: p.onSurface)),
                const SizedBox(height: 4),
                Text('Henüz tahsilat kaydı bulunmuyor',
                    style: TextStyle(fontSize: 13, color: p.ink3)),
              ]),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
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
    final method = (m['method'] ?? '').toString();
    final cust = names[(m['customer_id'] ?? '').toString()] ?? '';
    final title = cust.isEmpty ? (paymentMethodLabels[method] ?? method) : cust;
    final date = (m['received_at'] ?? '').toString().split('T').first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.goPaymentDetail('${m['id']}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
              boxShadow: p.shadowSm,
            ),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                    color: p.accentBg, borderRadius: BorderRadius.circular(13)),
                alignment: Alignment.center,
                child: Icon(
                    paymentMethodIcons[method] ?? Icons.payments_outlined,
                    color: p.accentInk,
                    size: 22),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: p.onSurface)),
                      const SizedBox(height: 3),
                      Text(
                          '${paymentMethodLabels[method] ?? method}${date.isEmpty ? '' : ' · $date'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: p.ink3)),
                    ]),
              ),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(
                    money(m['amount'],
                        currency: (m['currency'] ?? '').toString()),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: p.onSurface)),
                const SizedBox(height: 2),
                Text('tutar', style: TextStyle(fontSize: 11, color: p.ink3)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- shared

Widget _errBox(BuildContext context, String? err) {
  final p = context.palette;
  return Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.error_outline, color: p.danger, size: 28),
      const SizedBox(height: 10),
      Text(err ?? 'Hata', style: TextStyle(color: p.onSurface)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<PaymentListCubit>().load(),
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
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, s) => HanioPager(
        page: s.page,
        pageSize: s.pageSize,
        total: s.total,
        inline: compact,
        onPage: context.read<PaymentListCubit>().setPage,
      ),
    );
  }
}
