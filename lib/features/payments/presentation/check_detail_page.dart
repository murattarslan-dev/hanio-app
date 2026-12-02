import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/check_lifecycle.dart';
import '../logic/checks_cubit.dart';
import '../payments_module.dart';
import 'checks_page.dart' show checkStatusTone;
import 'widgets/check_action_dialog.dart';
import 'widgets/check_attachments.dart';
import '../../../l10n/l10n.dart';

/// Cek/senet detayi: bilgiler, yasam dongusu aksiyonlari (tahsile ver,
/// tahsil edildi, karsiliksiz, iade), gecmis, belgeler (foto/PDF), alindigi
/// ve verildigi odemeler; portfoydeyse "Tedarikciye ver".
class CheckDetailPage extends StatelessWidget {
  const CheckDetailPage({super.key, required this.id, this.repository});
  final String id;
  final PaymentRepository? repository;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? PaymentRepository();
    return BlocProvider(
      create: (_) => CheckDetailCubit(repo, id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<CheckDetailCubit>().load(),
        child: _View(repo: repo, id: id),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.repo, required this.id});
  final PaymentRepository repo;
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CheckDetailCubit, CheckDetailState>(
        builder: (context, s) {
      final cubit = context.read<CheckDetailCubit>();
      final loaded = s.status == CheckDetailStatus.loaded;
      final no = (s.check['check_no'] ?? '').toString();
      final noun = s.check['kind'] == 'promissory_note'
          ? context.l10n.paymentsCheckKindNote
          : context.l10n.paymentsCheckKindCheck;
      // Kabuk basligi: "Çek 12345" / "Senet S-1001".
      return ShellTitle(
        title: !loaded
            ? null
            : (no.isEmpty ? noun : context.l10n.paymentsCheckTitle(noun, no)),
        child: Scaffold(
          body: switch (s.status) {
            CheckDetailStatus.loading =>
              const Center(child: CircularProgressIndicator()),
            CheckDetailStatus.error => RefreshIndicator(
                onRefresh: cubit.load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 80, 16, 116),
                  children: [HanioError(message: s.error, onRetry: cubit.load)],
                ),
              ),
            CheckDetailStatus.loaded => RefreshIndicator(
                onRefresh: cubit.load, child: _content(context, s)),
          },
        ),
      );
    });
  }

  Widget _content(BuildContext context, CheckDetailState s) {
    final p = context.palette;
    final c = s.check;
    final senet = c['kind'] == 'promissory_note';
    final status = (c['status'] ?? '').toString();
    final cur = (c['currency'] ?? 'TRY').toString();
    final no = (c['check_no'] ?? '').toString();
    final due = checkDate(c['due_date']);
    final days = (c['days_to_due'] as num?)?.toInt();
    String str(String k) => (c[k] ?? '').toString();

    final rows = <(IconData, String, String)>[
      (
        Icons.person_outline,
        context.l10n.paymentsCheckFrom,
        str('customer_name')
      ),
      (
        Icons.badge_outlined,
        senet
            ? context.l10n.paymentsCheckDebtor
            : context.l10n.paymentsCheckDrawer,
        str('drawer_name')
      ),
      if (senet)
        (
          Icons.shield_outlined,
          context.l10n.paymentsCheckGuarantor,
          str('guarantor_name')
        ),
      if (!senet)
        (
          Icons.account_balance_outlined,
          context.l10n.paymentsCheckBank,
          str('bank_name')
        ),
      (Icons.event_outlined, context.l10n.paymentsCheckDueLabel, due),
      if (status == 'endorsed')
        (
          Icons.north_east,
          context.l10n.paymentsCheckEndorsedTo,
          str('endorsed_to_name')
        ),
      if (status == 'endorsed')
        (
          Icons.event_available_outlined,
          context.l10n.paymentsCheckEndorsedAt,
          checkDate(c['endorsed_at'])
        ),
      if (status == 'deposited')
        (
          Icons.account_balance_outlined,
          context.l10n.paymentsCheckDepositAccount,
          str('deposit_account_name')
        ),
      if (status == 'collected' || status == 'bounced')
        (
          Icons.event_available_outlined,
          status == 'collected'
              ? context.l10n.paymentsCheckCollectedAt
              : context.l10n.paymentsCheckBouncedAt,
          checkDate(c['settled_at'])
        ),
    ].where((r) => r.$3.isNotEmpty).toList();

    return HanioBody(children: [
      HanioCard(
        child: Column(children: [
          LayoutBuilder(
              builder: (context, box) => Row(children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: senet ? p.accentBg : p.primaryTint,
                          borderRadius: BorderRadius.circular(14)),
                      child: Icon(
                          senet
                              ? Icons.description_outlined
                              : Icons.receipt_outlined,
                          color: senet ? p.accentInk : p.primaryInk),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${checkKindLabels[c['kind']] ?? context.l10n.paymentsCheckKindCheck}${no.isEmpty ? '' : ' $no'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.type.subtitle),
                            const SizedBox(height: 4),
                            HanioChip(checkStatusLabels[status] ?? status,
                                tone: checkStatusTone(status)),
                          ]),
                    ),
                    const SizedBox(width: 8),
                    // Tutar en fazla %45; buyuk tutar cek no'yu sikistirmaz.
                    ConstrainedBox(
                      constraints:
                          BoxConstraints(maxWidth: box.maxWidth * 0.45),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(money(c['amount'], currency: cur),
                                  style: context.type.headline),
                            ),
                            if (status == 'in_portfolio' && days != null)
                              Text(dueText(days),
                                  textAlign: TextAlign.right,
                                  style: context.type.caption.copyWith(
                                    color: days <= 7 ? p.accentInk : p.ink3,
                                    fontWeight: FontWeight.w700,
                                  )),
                          ]),
                    ),
                  ])),
          if (s.canEndorse) ...[
            const SizedBox(height: 14),
            HanioButton(context.l10n.paymentsCheckEndorse,
                icon: Icons.north_east,
                expand: true,
                onPressed: () => context.goEndorseCheck(id)),
          ],
          if (s.actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              // Islem surerken tum aksiyonlar kilitli (cift kayit olmasin).
              for (final a in s.actions)
                OutlinedButton.icon(
                  key: ValueKey('check-action-$a'),
                  style: a == 'bounce'
                      ? OutlinedButton.styleFrom(foregroundColor: p.danger)
                      : null,
                  onPressed: s.busy ? null : () => _act(context, s, a),
                  icon: s.busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(_actionIcons[a] ?? Icons.check, size: 18),
                  label: Text(checkActionLabels[a] ?? a),
                ),
            ]),
          ],
        ]),
      ),
      HanioSectionCard(
        label: context.l10n.paymentsSectionInfo,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++)
            HanioInfoRow(
                icon: rows[i].$1,
                label: rows[i].$2,
                value: rows[i].$3,
                divider: i != rows.length - 1),
        ]),
      ),
      if (s.events.isNotEmpty)
        HanioSectionCard(
          label: context.l10n.paymentsNotesHistory,
          child: CheckEventTimeline(events: s.events),
        ),
      HanioSectionCard(
        label: context.l10n.paymentsSectionDocuments(s.attachments.length),
        child: CheckAttachmentsField(
          files: s.attachments,
          upload: repo.uploadFile,
          onAdded: (f) => context.read<CheckDetailCubit>().addAttachment(f),
          onRemove: (f) => _remove(context, f),
        ),
      ),
      if (s.payment != null || s.endorsedPayment != null)
        HanioSectionCard(
          label: context.l10n.paymentsSectionMovements,
          child: Column(children: [
            if (s.payment != null)
              _payRow(context, s.payment!,
                  context.l10n.paymentsCheckReceivedPayment, Icons.south_west),
            if (s.endorsedPayment != null)
              _payRow(context, s.endorsedPayment!,
                  context.l10n.paymentsCheckEndorsedPayment, Icons.north_east),
          ]),
        ),
    ]);
  }

  Future<void> _act(
      BuildContext context, CheckDetailState s, String action) async {
    final input = await showCheckActionDialog(context,
        action: action, check: s.check, repo: repo);
    if (input == null || !context.mounted) return;
    final err = await context.read<CheckDetailCubit>().act(action,
        accountId: input.accountId, date: input.date, note: input.note);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ??
            context.l10n.paymentsCheckActionSaved(
                checkEventLabels[action] ?? action))));
  }

  Future<void> _remove(BuildContext context, Map<String, dynamic> f) async {
    final name = (f['file_name'] ?? '').toString();
    final ok = await confirmAction(context,
        title: context.l10n.paymentsDocDeleteTitle,
        message: context.l10n.paymentsDocDeleteMessage(
            name.isEmpty ? context.l10n.paymentsDocDeleteThis : name),
        confirmLabel: context.l10n.paymentsDelete);
    if (!ok || !context.mounted) return;
    final err = await context.read<CheckDetailCubit>().removeAttachment(f);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Widget _payRow(BuildContext context, Map<String, dynamic> pay, String label,
      IconData icon) {
    final p = context.palette;
    final date = checkDate(pay['received_at']);
    return InkWell(
      onTap: () => context.goPaymentDetail('${pay['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Icon(icon, size: 18, color: p.ink2),
          const SizedBox(width: 10),
          Expanded(
              child: Text(label,
                  style:
                      context.type.body.copyWith(fontWeight: FontWeight.w700))),
          Text(date, style: context.type.label.copyWith(color: p.ink3)),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right, size: 18, color: p.ink3),
        ]),
      ),
    );
  }
}

const _actionIcons = {
  'deposit': Icons.account_balance_outlined,
  'collect': Icons.check_circle_outline,
  'bounce': Icons.report_gmailerrorred_outlined,
  'return': Icons.undo,
};

/// Yasam dongusu gecmisi: islem, tarih, kim, hangi hesap, not.
class CheckEventTimeline extends StatelessWidget {
  const CheckEventTimeline({super.key, required this.events});
  final List<Map<String, dynamic>> events;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      for (var i = 0; i < events.length; i++)
        Builder(builder: (_) {
          final e = events[i];
          final action = (e['action'] ?? '').toString();
          final meta = [
            checkDate(e['occurred_at']),
            (e['user_name'] ?? '').toString(),
            (e['account_name'] ?? '').toString(),
          ].where((x) => x.isNotEmpty).join(' · ');
          final note = (e['note'] ?? '').toString();
          final bad = action == 'bounce' || action == 'cancel';
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Column(children: [
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                      color: bad ? p.danger : p.primary,
                      shape: BoxShape.circle),
                ),
              ]),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(checkEventLabels[action] ?? action,
                          style: context.type.body
                              .copyWith(fontWeight: FontWeight.w700)),
                      if (meta.isNotEmpty)
                        Text(meta, style: context.type.caption),
                      if (note.isNotEmpty)
                        Text(note, style: context.type.label),
                    ]),
              ),
            ]),
          );
        }),
    ]);
  }
}
