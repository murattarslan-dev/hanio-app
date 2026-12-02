import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/check_lifecycle.dart';
import '../logic/checks_cubit.dart';
import '../payments_module.dart';
import '../../../l10n/l10n.dart';

/// Cek/Senet Portfoyu: durum ve ture gore liste, vadesi yaklasanlar.
class ChecksPage extends StatelessWidget {
  const ChecksPage({super.key, this.repository, this.status});
  final PaymentRepository? repository;

  /// Acilista secili durum filtresi (`checkFilterChips` degeri; '' = tumu).
  final String? status;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ChecksCubit(repository ?? PaymentRepository(), status: status),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<ChecksCubit>().load(),
        child: const _ChecksView(),
      ),
    );
  }
}

class _ChecksView extends StatelessWidget {
  const _ChecksView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ChecksCubit, ChecksState>(builder: (context, s) {
      final cubit = context.read<ChecksCubit>();
      final p = context.palette;
      final totals = s.portfolioTotals;
      // Asagi cekip yenileme (liste korunur).
      return Scaffold(
        body: RefreshIndicator(
          onRefresh: cubit.load,
          child: HanioBody(children: [
            if (s.filter == 'in_portfolio' && s.status == ChecksStatus.loaded)
              HanioKpiGrid(tiles: [
                HanioKpiTile(
                  label: context.l10n.paymentsChecksInPortfolio,
                  value: totals.isEmpty
                      ? '0'
                      : totals.entries
                          .map((e) => money(e.value, currency: e.key))
                          .join(' + '),
                ),
                HanioKpiTile(
                  label: context.l10n.paymentsChecksDueSoon,
                  value: '${s.dueSoon}',
                  valueColor: s.dueSoon > 0 ? p.accentInk : null,
                ),
              ]),
            HanioFilterChips(
              filters: [
                for (final f in checkFilterChips) HanioFilter(f.$2, f.$1),
                HanioFilter('', context.l10n.paymentsFilterAll),
              ],
              selected: s.filter,
              onSelect: cubit.setFilter,
            ),
            HanioFilterChips(
              filters: [
                HanioFilter('', context.l10n.paymentsChecksKindAll),
                HanioFilter(
                    'promissory_note', context.l10n.paymentsCheckKindNote),
                HanioFilter('check', context.l10n.paymentsCheckKindCheck)
              ],
              selected: s.kind,
              onSelect: cubit.setKind,
            ),
            ..._body(context, s),
          ]),
        ),
      );
    });
  }

  List<Widget> _body(BuildContext context, ChecksState s) {
    if (s.status == ChecksStatus.error && s.items.isEmpty) {
      return [
        HanioError(
            message: s.error, onRetry: () => context.read<ChecksCubit>().load())
      ];
    }
    if (s.status == ChecksStatus.loading && s.items.isEmpty) {
      return [
        const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator()))
      ];
    }
    if (s.items.isEmpty) {
      return [
        HanioEmptyState(
          icon: Icons.description_outlined,
          title: s.filter == 'in_portfolio'
              ? context.l10n.paymentsChecksEmptyPortfolio
              : context.l10n.paymentsEmptyNoRecords,
          subtitle: context.l10n.paymentsChecksEmptyHint,
        ),
      ];
    }
    return [
      for (final c in s.items)
        CheckListTile(
            check: c, onTap: () => context.goCheckDetail('${c['id']}'))
    ];
  }
}

/// Portfoy satiri: tur ikonu, no/cari, vade + kalan gun, tutar, durum.
class CheckListTile extends StatelessWidget {
  const CheckListTile({super.key, required this.check, this.onTap});
  final Map<String, dynamic> check;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = check;
    final senet = c['kind'] == 'promissory_note';
    final status = (c['status'] ?? '').toString();
    final no = (c['check_no'] ?? '').toString();
    final from = (c['customer_name'] ?? c['drawer_name'] ?? '').toString();
    final to = (c['endorsed_to_name'] ?? '').toString();
    final bank = (c['deposit_account_name'] ?? '').toString();
    final due = checkDate(c['due_date']);
    final days = (c['days_to_due'] as num?)?.toInt();
    final files = (c['attachment_count'] as num?)?.toInt() ?? 0;
    final soon = status == 'in_portfolio' && days != null && days <= 7;

    final who = status == 'endorsed' && to.isNotEmpty
        ? '→ $to'
        : status == 'deposited' && bank.isNotEmpty
            ? '$from · $bank'
            : from;
    final when = [
      context.l10n.paymentsChecksDue(due),
      if (status == 'in_portfolio' && days != null) dueText(days),
    ].join(' · ');

    return HanioListCard(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: senet ? p.accentBg : p.primaryTint,
            borderRadius: BorderRadius.circular(11)),
        child: Icon(senet ? Icons.description_outlined : Icons.receipt_outlined,
            size: 19, color: senet ? p.accentInk : p.primaryInk),
      ),
      title: Text(
        '${checkKindLabels[c['kind']] ?? context.l10n.paymentsCheckKindCheck}${no.isEmpty ? '' : ' $no'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(who.isEmpty ? when : '$who\n$when',
          maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                  money(c['amount'],
                      currency: (c['currency'] ?? 'TRY').toString()),
                  style: context.type.button),
            ),
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (files > 0) ...[
                Icon(Icons.attach_file, size: 13, color: p.ink3),
                Text('$files', style: context.type.caption),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: HanioChip(
                  checkStatusLabels[status] ?? status,
                  tone: soon ? HanioTone.amber : checkStatusTone(status),
                  icon: soon ? Icons.schedule : null,
                ),
              ),
            ]),
          ]),
    );
  }
}

/// Durum rozetinin tonu: portfoy/tahsilde teal, karsiliksiz kirmizi.
HanioTone checkStatusTone(String status) => switch (status) {
      'in_portfolio' || 'deposited' => HanioTone.teal,
      'bounced' => HanioTone.danger,
      'returned' => HanioTone.amber,
      _ => HanioTone.neutral,
    };
