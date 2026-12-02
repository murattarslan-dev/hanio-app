import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/partner_picker.dart';
import '../../auth/data/models/user.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/payment_repository.dart';
import '../logic/cash_account_cubit.dart';
import '../logic/checks_cubit.dart' show checkDate;
import '../logic/supplier_account.dart';
import '../logic/transfer_math.dart';
import '../payments_module.dart';
import 'widgets/info_tip.dart';
import 'widgets/pos_rates_card.dart';
import 'widgets/transfer_dialog.dart';
import '../../../l10n/l10n.dart';

/// Kasa/hesap detayi: bakiye, odenen komisyon ozeti, "Hesaba aktar" ve
/// hareketler (tahsilat, aktarim, komisyon gideri, cek/senet). Temsilci
/// kasasinda sahibi "Kasaya teslim et" ile merkeze aktarir; sirket sahibi
/// kasaya temsilci atar.
class CashAccountDetailPage extends StatelessWidget {
  const CashAccountDetailPage(
      {super.key, required this.id, this.repository, this.currentUser});
  final String id;
  final PaymentRepository? repository;

  /// Oturumdaki kullanici (testte verilir; yoksa AuthCubit'ten).
  final User? currentUser;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? PaymentRepository();
    User? me = currentUser;
    if (me == null) {
      try {
        me = context.read<AuthCubit>().state.user;
      } catch (_) {
        // AuthCubit yok (test): kullanici bilinmiyor, API yine denetler.
      }
    }
    return BlocProvider(
      create: (_) => CashAccountCubit(repo, id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<CashAccountCubit>().load(),
        child: _View(repo: repo, me: me),
      ),
    );
  }
}

/// Kasayi temsilci olarak kullanici mi tutuyor (teslim butonu).
bool canHandOver(Map<String, dynamic> account, String? userId) =>
    userId != null &&
    userId.isNotEmpty &&
    '${account['owner_user_id'] ?? ''}' == userId &&
    account['type'] == 'cash' &&
    (parseNum(account['balance']) ?? 0) > 0.005;

class _View extends StatelessWidget {
  const _View({required this.repo, this.me});
  final PaymentRepository repo;
  final User? me;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CashAccountCubit, CashAccountState>(
        builder: (context, s) {
      final cubit = context.read<CashAccountCubit>();
      final loaded = s.status == CashAccountStatus.loaded;
      final name = loaded ? (s.account['name'] ?? '').toString() : '';
      // Kabuk basligi kasanin adi (yuklenince).
      return ShellTitle(
        title: name.isEmpty ? null : name,
        child: Scaffold(
          body: switch (s.status) {
            CashAccountStatus.loading =>
              const Center(child: CircularProgressIndicator()),
            CashAccountStatus.error => RefreshIndicator(
                onRefresh: cubit.load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 80, 16, 116),
                  children: [HanioError(message: s.error, onRetry: cubit.load)],
                ),
              ),
            // Asagi cekip yenileme (veri korunur).
            CashAccountStatus.loaded => RefreshIndicator(
                onRefresh: cubit.load, child: _content(context, s)),
          },
        ),
      );
    });
  }

  /// [amount]: dolu gelecek tutar (vadesi dolan tahsilat). Verilmezse vadeli
  /// hesapta vadesi dolan toplam, digerlerinde tum bakiye.
  /// [commissionRate]: vade satirindaki kart tahsilatinin orani (taksite gore).
  Future<void> _transfer(BuildContext context, CashAccountState s,
      {double? amount, double? commissionRate}) async {
    amount ??= s.isTerm && s.maturedTotal > 0 ? s.maturedTotal : null;
    final ok = await showTransferDialog(context,
        repo: repo,
        source: s.account,
        amount: amount,
        commissionRate: commissionRate);
    if (ok == true && context.mounted) {
      await context.read<CashAccountCubit>().load();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.paymentsTransferSaved)));
      }
    }
  }

  Future<void> _handOver(BuildContext context, CashAccountState s) async {
    final ok = await showTransferDialog(context,
        repo: repo, source: s.account, handover: true);
    if (ok == true && context.mounted) {
      await context.read<CashAccountCubit>().load();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.paymentsHandoverDone)));
      }
    }
  }

  /// Sirket sahibi: kasaya temsilci ata / kaldir.
  Future<void> _assignOwner(BuildContext context, CashAccountState s) async {
    final cubit = context.read<CashAccountCubit>();
    List<Map<String, dynamic>> users;
    try {
      users = await repo.users();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
      return;
    }
    if (!context.mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => _OwnerDialog(
          users: users, current: (s.account['owner_user_id'] ?? '').toString()),
    );
    if (picked == null) return;
    final err = await cubit.update({'owner_user_id': picked});
    if (err == null) {
      await cubit.load();
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  /// Tedarikci bagla / degistir (yalniz banka hesabi; hareketli hesabi API reddeder).
  Future<void> _linkSupplier(BuildContext context) async {
    final cubit = context.read<CashAccountCubit>();
    final picked = await showPartnerPicker(context,
        title: context.l10n.paymentsFormPickSupplier,
        search: (q) => repo.searchPartners(q: q, role: 'supplier'));
    if (picked == null || !context.mounted) return;
    final err = await cubit.update({'supplier_id': '${picked['id']}'});
    if (err == null) await cubit.load();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(err ?? context.l10n.paymentsSupplierAccLinkedDone)));
    }
  }

  Future<void> _unlinkSupplier(BuildContext context) async {
    final cubit = context.read<CashAccountCubit>();
    final ok = await confirmAction(context,
        title: context.l10n.paymentsSupplierAccUnlinkTitle,
        message: context.l10n.paymentsSupplierAccUnlinkMessage,
        confirmLabel: context.l10n.paymentsSupplierAccUnlink);
    if (!ok || !context.mounted) return;
    final err = await cubit.update({'supplier_id': ''});
    if (err == null) await cubit.load();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(err ?? context.l10n.paymentsSupplierAccUnlinkedDone)));
    }
  }

  Future<void> _edit(BuildContext context, CashAccountState s) async {
    final cubit = context.read<CashAccountCubit>();
    // Kayit diyalog icinde yapilir; hata diyalogda gorunur.
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _EditAccountDialog(account: s.account, onSave: cubit.update),
    );
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.paymentsAccountUpdated)));
    }
  }

  Future<void> _undo(BuildContext context, Map<String, dynamic> tx) async {
    final cubit = context.read<CashAccountCubit>();
    final yes = await confirmAction(context,
        title: context.l10n.paymentsTransferUndoTitle,
        message: context.l10n.paymentsTransferUndoMessage,
        confirmLabel: context.l10n.paymentsTransferUndoButton);
    if (!yes) return;
    final err = await cubit.undoTransfer('${tx['ref_id']}');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err ?? context.l10n.paymentsTransferUndone)));
    }
  }

  Widget _content(BuildContext context, CashAccountState s) {
    final p = context.palette;
    final a = s.account;
    final type = (a['type'] ?? '').toString();
    final cur = s.currency;
    final cubit = context.read<CashAccountCubit>();

    return HanioBody(children: [
      HanioCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: p.primaryTint,
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(accountIcon(type), color: p.primaryInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((a['name'] ?? '').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.subtitle),
                    const SizedBox(height: 5),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      HanioChip(accountTypeLabels[type] ?? type,
                          tone: HanioTone.neutral),
                      HanioChip(
                          a['is_liquid'] == true
                              ? context.l10n.paymentsCashLiquid
                              : context.l10n.paymentsCashTerm,
                          tone: a['is_liquid'] == true
                              ? HanioTone.teal
                              : HanioTone.amber),
                      if (s.commissionRate > 0)
                        HanioChip(
                            context.l10n.paymentsCashCommissionChip(
                                rateText(s.commissionRate)),
                            tone: HanioTone.neutral),
                    ]),
                  ]),
            ),
            IconButton(
              tooltip: context.l10n.paymentsEdit,
              onPressed: () => _edit(context, s),
              icon: Icon(Icons.edit_outlined, color: p.ink2),
            ),
          ]),
          const SizedBox(height: 14),
          Text(context.l10n.paymentsBalanceLabel,
              style:
                  context.type.caption.copyWith(fontWeight: FontWeight.w600)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(money(s.balance, currency: cur),
                style: context.type.display),
          ),
          if (s.isTerm && s.balance > 0) ...[
            const SizedBox(height: 4),
            Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: context.l10n.paymentsAccountMatured(
                          money(s.maturedTotal, currency: cur)),
                      style: TextStyle(
                          color: s.maturedTotal > 0 ? p.primaryInk : p.ink3,
                          fontWeight: FontWeight.w700)),
                  TextSpan(
                      text: context.l10n.paymentsAccountUpcoming(
                          money(s.upcomingTotal, currency: cur)),
                      style: TextStyle(color: p.ink3)),
                ]),
                style: context.type.bodySm.copyWith(color: p.onSurface)),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('account-insights'),
              onPressed: () =>
                  context.goPaymentInsights(accountId: '${a['id']}'),
              icon: const Icon(Icons.insights_outlined, size: 18),
              label: Text(context.l10n.paymentsAccountInsights),
            ),
          ),
          if (canHandOver(a, me?.id)) ...[
            const SizedBox(height: 14),
            HanioButton(context.l10n.paymentsHandoverTitle,
                key: const ValueKey('handover'),
                icon: Icons.move_down,
                expand: true,
                onPressed: () => _handOver(context, s)),
          ] else if (s.canTransfer) ...[
            const SizedBox(height: 14),
            HanioButton(context.l10n.paymentsTransferTitle,
                icon: Icons.swap_horiz,
                expand: true,
                onPressed: () => _transfer(context, s)),
          ],
        ]),
      ),
      if (type == 'cash' &&
          (me?.role == 'owner' || '${a['owner_user_id'] ?? ''}'.isNotEmpty))
        HanioSectionCard(
          label: context.l10n.paymentsCashOwnerSection,
          action: me?.role == 'owner'
              ? TextButton(
                  key: const ValueKey('assign-owner'),
                  onPressed: () => _assignOwner(context, s),
                  child: Text(context.l10n.paymentsChange))
              : null,
          child: Text(
            '${a['owner_user_id'] ?? ''}'.isEmpty
                ? context.l10n.paymentsCashOwnerNone
                : context.l10n
                    .paymentsCashOwnerSet('${a['owner_name'] ?? '—'}'),
            style: context.type.bodySm,
          ),
        ),
      if (isSupplierLinked(a))
        HanioSectionCard(
          key: const ValueKey('supplier-link'),
          label: context.l10n.paymentsSupplierAccSection,
          action: TextButton(
              key: const ValueKey('unlink-supplier'),
              onPressed: () => _unlinkSupplier(context),
              child: Text(context.l10n.paymentsSupplierAccUnlink)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.paymentsSupplierAccLinked(supplierNameOf(a)),
                style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(context.l10n.paymentsSupplierAccLinkedInfo(supplierNameOf(a)),
                style: context.type.bodySm),
          ]),
        )
      else if (canLinkSupplier(a))
        HanioSectionCard(
          key: const ValueKey('supplier-link'),
          label: context.l10n.paymentsSupplierAccSection,
          action: TextButton(
              key: const ValueKey('link-supplier'),
              onPressed: () => _linkSupplier(context),
              child: Text(context.l10n.paymentsSupplierAccLink)),
          child: Text(context.l10n.paymentsSupplierAccNone,
              style: context.type.bodySm),
        ),
      // Taksit tablosu: tedarikci POS'unda bizim odedigimiz vade farki.
      if (type == 'credit_card')
        PosRatesCard(
            key: ValueKey('pos-${a['id']}'),
            accountId: '${a['id']}',
            repo: repo),
      // Tedarikciye bagli POS'ta para bizde beklemez: vade takvimi yok.
      if (s.isTerm && !isSupplierLinked(a)) ...[
        Row(children: [
          Flexible(
            child: HanioSectionLabel(s.maturityDays > 0
                ? context.l10n.paymentsMaturityTitleDays(s.maturityDays)
                : context.l10n.paymentsMaturityTitle),
          ),
          InfoTip(PaymentTerms.blocked(context)),
        ]),
        if (s.maturities.isEmpty)
          HanioEmptyState(
            icon: Icons.event_available_outlined,
            title: context.l10n.paymentsMaturityEmptyTitle,
            subtitle: s.maturityDays > 0
                ? context.l10n.paymentsMaturityEmptyDays(s.maturityDays)
                : context.l10n.paymentsMaturityEmptyNoDays,
          ),
        for (final m in s.maturities)
          _MaturityRow(
            m: m,
            currency: cur,
            onTransfer: s.canTransfer
                ? () => _transfer(context, s,
                    amount: (m['remaining'] as num?)?.toDouble(),
                    commissionRate: parseNum(m['commission_rate']))
                : null,
          ),
      ],
      HanioKpiGrid(tiles: [
        HanioKpiTile(
            label: context.l10n.paymentsAccountTotalIn,
            value: money(s.totalIn, currency: cur)),
        HanioKpiTile(
            label: context.l10n.paymentsAccountTransferredNet,
            value: money(s.transferredOut, currency: cur)),
        HanioKpiTile(
          label: s.commissionCount > 0
              ? context.l10n
                  .paymentsAccountCommissionPaidCount(s.commissionCount)
              : context.l10n.paymentsAccountCommissionPaid,
          value: money(s.commissionTotal, currency: cur),
          valueColor: s.commissionTotal > 0 ? p.danger : null,
        ),
        HanioKpiTile(
          label: context.l10n.paymentsAccountAvgCommission,
          value: s.transferredOut + s.commissionTotal > 0
              ? '%${rateText(((s.commissionTotal / (s.transferredOut + s.commissionTotal)) * 10000).round() / 100)}'
              : '—',
        ),
      ]),
      HanioSectionLabel(context.l10n.paymentsAccountMovements(s.total)),
      HanioFilterChips(
        filters: [
          for (final e in accountTxFilters.entries) HanioFilter(e.key, e.value)
        ],
        selected: s.filter,
        onSelect: cubit.setFilter,
      ),
      if (s.txLoading) const LinearProgressIndicator(minHeight: 2),
      if (s.items.isEmpty && !s.txLoading)
        HanioEmptyState(
          icon: Icons.receipt_long_outlined,
          title: s.filter == 'commission'
              ? context.l10n.paymentsAccountNoCommission
              : context.l10n.paymentsAccountNoMovements,
          subtitle: s.filter == 'commission'
              ? context.l10n.paymentsAccountNoCommissionHint
              : null,
        ),
      for (final t in s.items)
        _TxRow(tx: t, currency: cur, onUndo: () => _undo(context, t)),
      if (s.total > CashAccountState.pageSize)
        HanioPager(
          page: s.page,
          pageSize: CashAccountState.pageSize,
          total: s.total,
          onPage: cubit.setPage,
          noun: context.l10n.paymentsPagerNounMovement,
        ),
    ]);
  }
}

/// Vade takvimi satiri: kimden/ne zaman alindi, vade, kalan gun ve kalan tutar.
/// Vadesi dolanlarda "Hesaba aktar" (kalan tutarla dolu acilir).
class _MaturityRow extends StatelessWidget {
  const _MaturityRow(
      {required this.m, required this.currency, this.onTransfer});
  final Map<String, dynamic> m;
  final String currency;
  final VoidCallback? onTransfer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kind = (m['kind'] ?? '').toString();
    final matured = m['matured'] == true;
    final days = (m['days_to_due'] as num?)?.toInt() ?? 0;
    final remaining = (m['remaining'] as num?)?.toDouble() ?? 0;
    final amount = (m['amount'] as num?)?.toDouble() ?? 0;
    final title = switch (kind) {
      'opening' => context.l10n.paymentsMaturityOpening,
      'transfer' =>
        '← ${m['from_account_name'] ?? context.l10n.paymentsMaturityTransferFallback}',
      _ => (m['customer_name'] ?? context.l10n.paymentsMaturityPaymentFallback)
          .toString(),
    };
    final inst = (m['installments'] as num?)?.toInt();
    final commission = parseNum(m['commission']) ?? 0;
    final sub = [
      context.l10n.paymentsChecksDue(checkDate(m['due_date'])),
      if (kind == 'payment')
        context.l10n.paymentsMaturityReceived(checkDate(m['received_at'])),
      if (inst != null)
        inst <= 1
            ? context.l10n.paymentsSingleShot
            : context.l10n.paymentsInstallments(inst),
    ].join(' · ');
    final status = matured
        ? (days == 0
            ? context.l10n.paymentsMaturityToday
            : context.l10n.paymentsMaturityDone)
        : context.l10n.paymentsDaysLeft(days);

    return HanioListCard(
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: matured ? p.primaryTint : p.surfaceAlt,
            borderRadius: BorderRadius.circular(12)),
        child: Icon(matured ? Icons.event_available_outlined : Icons.schedule,
            size: 19, color: matured ? p.primaryInk : p.ink2),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(money(remaining, currency: currency),
              style: context.type.button),
        ),
        if (remaining < amount - 0.005)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('/ ${money(amount, currency: currency)}',
                style: context.type.micro),
          ),
      ]),
      footer: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.label.copyWith(
                  fontWeight: FontWeight.w800,
                  color: matured
                      ? p.primaryInk
                      : (days <= 7 ? p.accentInk : p.ink3),
                )),
            // Komisyon/net uzun: sag blokta tutari sikistirmasin, burada dursun.
            if (commission > 0.005)
              Text(
                  context.l10n.paymentsMaturityNet(
                      money(m['net'], currency: currency),
                      money(commission, currency: currency)),
                  key: const ValueKey('maturity-commission'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption),
          ]),
        ),
        if (matured && onTransfer != null)
          TextButton.icon(
            onPressed: onTransfer,
            icon: const Icon(Icons.swap_horiz, size: 18),
            label: Text(context.l10n.paymentsTransferTitle),
          ),
      ]),
    );
  }
}

IconData accountIcon(String type) => switch (type) {
      'bank' => Icons.account_balance_outlined,
      'credit_card' => Icons.credit_card_outlined,
      'check_portfolio' => Icons.receipt_long_outlined,
      _ => Icons.payments_outlined,
    };

/// Tek hareket satiri. Komisyon gider olarak (kirmizi) ayri gorunur;
/// aktarim satirlari geri alinabilir, tahsilat satiri odeme detayina gider.
class _TxRow extends StatelessWidget {
  const _TxRow(
      {required this.tx, required this.currency, required this.onUndo});
  final Map<String, dynamic> tx;
  final String currency;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ref = (tx['ref_type'] ?? '').toString();
    final out = tx['direction'] == 'out';
    final other = (tx['counterpart_account_name'] ?? '').toString();
    final customer = (tx['customer_name'] ?? '').toString();

    final (IconData icon, String title, Color bg, Color fg) = switch (ref) {
      'commission' => (
          Icons.percent,
          context.l10n.paymentsTxCommission,
          p.dangerBg,
          p.danger
        ),
      'transfer' => (
          out ? Icons.north_east : Icons.south_west,
          out
              ? context.l10n.paymentsTxTransferOut
              : context.l10n.paymentsTxTransferIn,
          p.primaryTint,
          p.primaryInk,
        ),
      'payment' => (
          out ? Icons.north_east : Icons.south_west,
          out
              ? context.l10n.paymentsTxPaymentOut
              : context.l10n.paymentsTxPaymentIn,
          out ? p.surfaceAlt : p.accentBg,
          out ? p.ink2 : p.accentInk,
        ),
      'check' => (
          Icons.receipt_outlined,
          (tx['description'] ??
                  (out
                      ? context.l10n.paymentsTxCheckOut
                      : context.l10n.paymentsTxCheckIn))
              .toString(),
          out ? p.surfaceAlt : p.accentBg,
          out ? p.ink2 : p.accentInk,
        ),
      _ => (
          Icons.edit_note,
          (tx['description'] ?? context.l10n.paymentsTxOther).toString(),
          p.surfaceAlt,
          p.ink2
        ),
    };

    // Karsi hesap adi alt satirin BASINDA: dar ekranda kirpilan tarih olsun, ad degil.
    final sub = <String>[
      if (ref == 'transfer' && other.isNotEmpty) out ? '→ $other' : '← $other',
      if (ref == 'commission' && tx['commission_rate'] != null)
        '%${rateText(((tx['commission_rate'] as num) * 100).round() / 100)}',
      if (ref == 'payment' && customer.isNotEmpty) customer,
      // Carisiz odeme: gider/gelir kategorisi (Kira, Personel, Vergi / SGK...).
      if (ref == 'payment' && customer.isEmpty)
        (tx['payment_category'] ?? '').toString(),
      checkDate(tx['occurred_at']),
    ].where((e) => e.isNotEmpty).join(' · ');

    final amount = money(tx['amount'], currency: currency);
    return HanioListCard(
      onTap: ref == 'payment' && tx['ref_id'] != null
          ? () => context.goPaymentDetail('${tx['ref_id']}')
          : null,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 19, color: fg),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(out ? '− $amount' : '+ $amount',
                  style: context.type.button.copyWith(
                      color: ref == 'commission'
                          ? p.danger
                          : (out ? p.onSurface : p.primaryInk))),
            ),
            if (tx['balance_after'] != null)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                    context.l10n.paymentsTxBalanceAfter(
                        money(tx['balance_after'], currency: currency)),
                    style: context.type.micro),
              ),
          ]),
        ),
        if (ref == 'transfer' || ref == 'commission')
          PopupMenuButton<String>(
            tooltip: context.l10n.paymentsActionsTooltip,
            icon: Icon(Icons.more_vert, size: 19, color: p.ink3),
            onSelected: (_) => onUndo(),
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'undo',
                  child: Text(context.l10n.paymentsTransferUndoButton))
            ],
          ),
      ]),
    );
  }
}

/// Ad, likitlik ve varsayilan komisyon orani. [onSave] hata mesaji ya da
/// null doner; diyalog yalniz basarida kapanir.
class _EditAccountDialog extends StatefulWidget {
  const _EditAccountDialog({required this.account, required this.onSave});
  final Map<String, dynamic> account;
  final Future<String?> Function(Map<String, dynamic> body) onSave;

  @override
  State<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends State<_EditAccountDialog> {
  late final _name =
      TextEditingController(text: (widget.account['name'] ?? '').toString());
  late final _rate = TextEditingController(
      text: rateText(parseNum(widget.account['commission_rate']) ?? 0));
  late final _days = TextEditingController(
      text: '${(widget.account['maturity_days'] as num?)?.toInt() ?? 0}');
  late bool _liquid = widget.account['is_liquid'] == true;
  late final _initial = (_name.text, _rate.text, _days.text, _liquid);

  String? _nameError;
  String? _rateError;
  String? _daysError;
  String? _error;
  bool _saving = false;

  bool get _dirty => (_name.text, _rate.text, _days.text, _liquid) != _initial;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    final rate = parseNum(_rate.text) ?? 0;
    final days = int.tryParse(_days.text.trim()) ?? 0;
    setState(() {
      _error = null;
      _nameError =
          requiredText(_name.text, message: context.l10n.paymentsNameRequired);
      _rateError = percentText(_rate.text) ??
          (rate >= 100 ? context.l10n.paymentsRateUnder100 : null);
      _daysError = !_liquid && (days < 0 || days > 365)
          ? context.l10n.paymentsDaysRange
          : null;
    });
    if (_nameError != null || _rateError != null || _daysError != null) return;
    setState(() => _saving = true);
    final err = await widget.onSave({
      'name': _name.text.trim(),
      'is_liquid': _liquid,
      'commission_rate': rate,
      if (!_liquid) 'maturity_days': days,
    });
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Text(context.l10n.paymentsAccountEditTitle),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _nameError = null),
                decoration: InputDecoration(
                    labelText: context.l10n.paymentsCashNameLabel,
                    errorText: _nameError)),
            Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.l10n.paymentsCashLiquidSwitch),
                  value: _liquid,
                  onChanged: (v) => setState(() => _liquid = v),
                )),
            if (!_liquid) ...[
              TextField(
                controller: _days,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() => _daysError = null),
                decoration: InputDecoration(
                  labelText: context.l10n.paymentsCashMaturityLabel,
                  suffixText: context.l10n.paymentsDaySuffix,
                  errorText: _daysError,
                  helperMaxLines: 2,
                  helperText: context.l10n.paymentsAccountMaturityHelper,
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _rate,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _rateError = null),
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                  labelText: context.l10n.paymentsCommissionRate,
                  suffixText: '%',
                  errorText: _rateError),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    style: context.type.bodySm.copyWith(color: p.danger)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : _close,
            child: Text(context.l10n.commonCancelForm)),
        FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(context.l10n.commonSave)),
      ],
    );
  }
}

/// Temsilci secimi: "" = kaldir. Vazgecilirse null.
class _OwnerDialog extends StatefulWidget {
  const _OwnerDialog({required this.users, required this.current});
  final List<Map<String, dynamic>> users;
  final String current;

  @override
  State<_OwnerDialog> createState() => _OwnerDialogState();
}

class _OwnerDialogState extends State<_OwnerDialog> {
  late String _value = widget.current;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.paymentsCashOwnerSection),
      content: SizedBox(
        width: 380,
        child: DropdownButtonFormField<String>(
          key: const ValueKey('owner-dropdown'),
          initialValue: _value,
          isExpanded: true,
          decoration:
              InputDecoration(labelText: context.l10n.paymentsOwnerLabel),
          items: [
            DropdownMenuItem(
                value: '', child: Text(context.l10n.paymentsOwnerNone)),
            for (final u in widget.users)
              DropdownMenuItem(
                  value: '${u['id']}',
                  child: Text('${u['name'] ?? u['email'] ?? ''}',
                      overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _value = v ?? ''),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonCancelForm)),
        FilledButton(
            onPressed: () => Navigator.pop(context, _value),
            child: Text(context.l10n.commonSave)),
      ],
    );
  }
}
