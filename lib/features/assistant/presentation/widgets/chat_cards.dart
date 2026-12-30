import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../orders/orders_module.dart';
import '../../../partners/partners_module.dart';
import '../../../payments/payments_module.dart';
import '../../../products/products_module.dart';
import '../../../tasks/tasks_module.dart';
import '../../../visits/visits_module.dart';
import '../../data/assistant_cards.dart';
import '../../logic/assistant_cubit.dart';

/// Kaydi sohbetin USTUNE acar (push); geri donunce sohbet yerinde durur. Sayfa
/// bu surede sesi kapatir.
typedef OpenRecord = Future<void> Function(Future<Object?> Function() push);

/// Liste satirinin hedefi; taninmayan tur dokunulmaz satir olur.
Future<Object?> Function()? _targetPush(BuildContext context, CardTarget? t) =>
    switch (t) {
      (type: 'customer', :final id) => () => context.pushPartnerDetail(id),
      (type: 'order', :final id) => () => context.pushOrderDetail(id),
      (type: 'payment', :final id) => () => context.pushPaymentDetail(id),
      (type: 'product', :final id) => () => context.pushProductDetail(id),
      (type: 'visit', :final id) => () => context.pushVisitDetail(id),
      (type: 'task', :final id) => () => context.pushTaskDetail(id),
      _ => null,
    };

class ChatCard extends StatelessWidget {
  const ChatCard(this.card,
      {super.key,
      required this.state,
      required this.choiceEnabled,
      required this.confirmEnabled,
      required this.open});

  final AssistantCard card;
  final AssistantState state;
  final bool choiceEnabled;
  final bool confirmEnabled;
  final OpenRecord open;

  @override
  Widget build(BuildContext context) => switch (card) {
        final PaymentCard c => _payment(context, c),
        final QuoteCard c => _quote(context, c),
        final ChoiceCard c => _choice(context, c),
        final ConfirmCard c => _confirm(context, c),
        final CustomerCard c => _customer(context, c),
        final ListCard c => _list(context, c),
      };

  // ---- Tahsilat ----

  Widget _payment(BuildContext context, PaymentCard c) {
    final l = context.l10n;
    final balance = c.customerBalance;
    return _Frame(children: [
      _RecordHead(c,
          kind: c.isOut ? l.assistantCardPaymentOut : l.assistantCardPayment,
          amount: c.amount,
          chip: HanioChip(l.assistantStatusSaved)),
      _Section(children: [
        ..._paymentFacts(l, c),
        if (balance != null)
          _Fact(
              balance < 0
                  ? l.assistantCustomerCredit
                  : l.assistantRemainingDebt,
              money(balance.abs(), currency: c.currency)),
      ]),
      _RecordActions(c,
          state: state,
          openLabel: l.assistantOpenRecord,
          onOpen: () => open(() => context.pushPaymentDetail(c.id)),
          undoTitle: l.assistantUndoPaymentTitle,
          undoText: l.assistantUndoPaymentText(c.code)),
    ]);
  }

  List<Widget> _paymentFacts(AppLocalizations l, PaymentCard c) => [
        if (c.method.isNotEmpty)
          _Fact(l.assistantMethod, paymentMethodNames[c.method] ?? c.method),
        if (c.accountName.isNotEmpty) _Fact(l.assistantAccount, c.accountName),
        if (dayText(c.date).isNotEmpty) _Fact(l.assistantDate, dayText(c.date)),
      ];

  // ---- Teklif ----

  Widget _quote(BuildContext context, QuoteCard c) {
    final l = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Frame(children: [
        _RecordHead(c,
            kind: l.assistantCardQuote,
            amount: c.grandTotal,
            chip: switch (c.status) {
              'confirmed' => HanioChip(l.assistantStatusConfirmed),
              'delivered' => HanioChip(l.assistantStatusDelivered),
              _ => HanioChip(l.assistantStatusDraft, tone: HanioTone.amber),
            }),
        ..._quoteSections(context, c),
        _RecordActions(c,
            state: state,
            openLabel: c.isDraft ? l.assistantOpenDraft : l.assistantOpenRecord,
            onOpen: () => open(() => context.pushOrderDetail(c.id)),
            undoTitle: l.assistantUndoQuoteTitle,
            undoText: l.assistantUndoQuoteText(c.code)),
      ]),
      if (c.isDraft) _Note(l.assistantQuoteNote),
    ]);
  }

  List<Widget> _quoteSections(BuildContext context, QuoteCard c) {
    final l = context.l10n;
    final plan = c.installments;
    return [
      _Section(children: [
        for (final i in c.items)
          _Fact(i.name, money(i.total),
              strong: true,
              detail: l.assistantItemLine(qty(i.quantity), money(i.unitPrice))),
        if (c.items.length > 1) _Fact(l.assistantSubtotal, money(c.subtotal)),
        _Fact(l.assistantVat, money(c.taxTotal)),
      ]),
      if (plan.isNotEmpty)
        _Section(children: [
          if (plan.length > 1 && c.equalInstallments)
            _Fact(
                l.assistantPlan,
                l.assistantPlanEqual(plan.length,
                    money(plan.first.amount, currency: c.currency)))
          else ...[
            Text(l.assistantPlan,
                style: context.type.body.copyWith(color: context.palette.ink2)),
            for (final i in plan)
              _Fact(dayText(i.dueDate), money(i.amount, currency: c.currency)),
          ],
        ]),
    ];
  }

  // ---- Islem ozeti (onay) ----

  Widget _confirm(BuildContext context, ConfirmCard c) {
    final l = context.l10n;
    final p = context.palette;
    final cubit = context.read<AssistantCubit>();
    final r = c.record;
    final (kind, amount) = switch (r) {
      PaymentCard() => (
          c.cancelling
              ? l.assistantConfirmPaymentCancel
              : l.assistantCardPayment,
          r.amount
        ),
      QuoteCard() => (
          c.cancelling ? l.assistantConfirmQuoteCancel : l.assistantCardQuote,
          r.grandTotal
        ),
    };
    final (label, tone) = switch (c.status) {
      ConfirmStatus.pending => (l.assistantConfirmPending, HanioTone.amber),
      ConfirmStatus.done => (l.assistantConfirmDone, HanioTone.teal),
      ConfirmStatus.cancelled => (
          l.assistantConfirmCancelled,
          HanioTone.neutral
        ),
      ConfirmStatus.superseded => (
          l.assistantConfirmSuperseded,
          HanioTone.neutral
        ),
      ConfirmStatus.expired => (l.assistantConfirmExpired, HanioTone.neutral),
    };
    return _Frame(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                flex: 3,
                child: Text(
                    r.code.isEmpty ? kind : l.assistantCardHead(kind, r.code),
                    style: context.type.bodySm
                        .copyWith(fontWeight: FontWeight.w700))),
            const SizedBox(width: 8),
            Expanded(
                flex: 2,
                child: Align(
                    alignment: Alignment.centerRight,
                    child: HanioChip(label, tone: tone))),
          ]),
          const SizedBox(height: 4),
          Text(money(amount, currency: r.currency),
              style: context.type.display),
          const SizedBox(height: 4),
          Text(r.customerName,
              style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
          if (c.contactName.isNotEmpty)
            Text(l.assistantConfirmContact(c.contactName),
                style: context.type.bodySm),
        ]),
      ),
      ...switch (r) {
        PaymentCard() => [_Section(children: _paymentFacts(l, r))],
        QuoteCard() => _quoteSections(context, r),
      },
      if (c.note.isNotEmpty || c.effects.isNotEmpty)
        _Section(children: [
          if (c.note.isNotEmpty)
            Text(l.assistantConfirmNote(c.note), style: context.type.body),
          for (final e in c.effects) Text(e, style: context.type.bodySm),
        ]),
      if (c.status == ConfirmStatus.pending && confirmEnabled)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
                child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: p.ink2,
                        minimumSize: const Size(48, 48),
                        side: BorderSide(color: p.line2)),
                    onPressed: () => cubit.decide(c, confirm: false),
                    child: Text(l.commonCancelForm))),
            const SizedBox(width: 10),
            Expanded(
                child: FilledButton(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: c.cancelling ? p.danger : null,
                        foregroundColor: c.cancelling ? p.onPrimary : null),
                    onPressed: () => cubit.decide(c, confirm: true),
                    child: Text(l.assistantConfirmYes))),
          ]),
        ),
    ]);
  }

  // ---- Secim ----

  Widget _choice(BuildContext context, ChoiceCard c) {
    if (c.options.isEmpty) return const SizedBox.shrink();
    final cubit = context.read<AssistantCubit>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Frame(title: c.title, children: [
        for (final o in c.options)
          _Row(
            title: o.label,
            detail: o.detail,
            trailing: o.badge == null
                ? null
                : HanioChip(o.badge!, tone: HanioTone.danger),
            button: true,
            onTap: choiceEnabled
                ? () => cubit.send(o.label,
                    selection: (type: c.kind, id: o.id, label: o.label))
                : null,
          ),
      ]),
      _Note(context.l10n.assistantChoiceHint),
    ]);
  }

  // ---- Musteri ----

  Widget _customer(BuildContext context, CustomerCard c) {
    final l = context.l10n;
    final p = context.palette;
    final debt = c.balance.abs() >= 0.005;
    return _Frame(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.name, style: context.type.title),
          const SizedBox(height: 4),
          if (!debt)
            Text(l.assistantNoDebt, style: context.type.bodySm)
          else ...[
            Text(c.balance > 0 ? l.assistantDebt : l.assistantCredit,
                style: context.type.bodySm),
            Text(money(c.balance.abs(), currency: c.currency),
                style: context.type.display),
          ],
        ]),
      ),
      if (c.overdueAmount > 0)
        _Section(children: [
          _Fact(
              l.assistantOverdue, money(c.overdueAmount, currency: c.currency),
              color: p.danger),
        ]),
      _Actions(children: [
        _Action(l.assistantOpenCustomer,
            onTap: () => open(() => context.pushPartnerDetail(c.id))),
      ]),
    ]);
  }

  // ---- Liste ----

  Widget _list(BuildContext context, ListCard c) {
    if (c.rows.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Frame(title: c.title, children: [
        for (final r in c.rows)
          _Row(
            title: r.title,
            detail: r.detail,
            trailing: r.value == null
                ? null
                : Text(r.value!,
                    textAlign: TextAlign.end,
                    style: context.type.body
                        .copyWith(fontWeight: FontWeight.w600)),
            onTap: switch (_targetPush(context, r.target)) {
              final push? => () => open(push),
              null => null,
            },
          ),
      ]),
      if (c.more) _Note(context.l10n.assistantMore),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Ortak kart parcalari
// ---------------------------------------------------------------------------

/// Kart zemini; cocuklar kenardan kenara, aralarinda ince cizgi.
class _Frame extends StatelessWidget {
  const _Frame({this.title = '', required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(HanioScale.rowRadius);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: p.shadowSm),
      child: Material(
        color: p.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: radius, side: BorderSide(color: p.line)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Text(title, style: context.type.label)),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: p.line),
            children[i],
          ],
        ]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            children[i],
          ],
        ]),
      );
}

/// Etiket solda, deger sagda.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value,
      {this.detail, this.strong = false, this.color});

  final String label;
  final String value;
  final String? detail;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: strong
                  ? context.type.body.copyWith(fontWeight: FontWeight.w700)
                  : context.type.body.copyWith(color: p.ink2)),
          if (detail != null) Text(detail!, style: context.type.bodySm),
        ]),
      ),
      const SizedBox(width: 12),
      Expanded(
          child: Text(value,
              textAlign: TextAlign.end,
              style: context.type.body
                  .copyWith(fontWeight: FontWeight.w600, color: color))),
    ]);
  }
}

class _Row extends StatelessWidget {
  const _Row(
      {required this.title,
      this.detail,
      this.trailing,
      this.button = false,
      this.onTap});

  final String title;
  final String? detail;
  final Widget? trailing;
  final bool button;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: button || onTap != null,
        enabled: button ? onTap != null : null,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.type.button),
                      if (detail != null)
                        Text(detail!, style: context.type.bodySm),
                    ]),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                Expanded(
                    flex: 2,
                    child: Align(
                        alignment: Alignment.centerRight, child: trailing!)),
              ],
            ]),
          ),
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(text, style: context.type.bodySm));
}

class _RecordHead extends StatelessWidget {
  const _RecordHead(this.card,
      {required this.kind, required this.amount, required this.chip});

  final RecordCard card;
  final String kind;
  final double amount;

  /// Gecerli kaydin durum cipi; iptalde "İptal edildi", kalici silinende
  /// "Silindi" gosterilir.
  final Widget chip;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              flex: 3,
              child: Text(l.assistantCardHead(kind, card.code),
                  style: context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w700))),
          const SizedBox(width: 8),
          Expanded(
              flex: 2,
              child: Align(
                  alignment: Alignment.centerRight,
                  child: card.gone
                      ? HanioChip(
                          card.deleted
                              ? l.assistantStatusDeleted
                              : l.assistantStatusCancelled,
                          tone: HanioTone.danger)
                      : chip)),
        ]),
        const SizedBox(height: 4),
        Text(money(amount, currency: card.currency),
            style: context.type.display.copyWith(
                color: card.gone ? p.ink3 : null,
                decoration: card.gone ? TextDecoration.lineThrough : null)),
        const SizedBox(height: 4),
        Text(card.customerName,
            style: context.type.body.copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// "Kaydı aç" + "Geri al" (yalniz `can_cancel`; istek surerken kilitli).
class _RecordActions extends StatelessWidget {
  const _RecordActions(this.card,
      {required this.state,
      required this.openLabel,
      required this.onOpen,
      required this.undoTitle,
      required this.undoText});

  final RecordCard card;
  final AssistantState state;
  final String openLabel;
  final VoidCallback onOpen;
  final String undoTitle;
  final String undoText;

  Future<void> _undo(BuildContext context) async {
    final cubit = context.read<AssistantCubit>();
    final ok = await confirmAction(context,
        title: undoTitle,
        message: undoText,
        confirmLabel: context.l10n.commonUndo);
    if (ok) await cubit.undo(card);
  }

  @override
  Widget build(BuildContext context) {
    // Kalici silinen kaydin acilacak detayi yok.
    if (card.deleted) return const SizedBox.shrink();
    final p = context.palette;
    final error = state.undoErrors[card.id];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (error != null)
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Semantics(
                liveRegion: true,
                child: Text(error,
                    style: context.type.bodySm.copyWith(color: p.danger)))),
      _Actions(children: [
        _Action(openLabel, onTap: onOpen),
        if (card.canCancel && !card.gone)
          _Action(context.l10n.commonUndo,
              color: p.danger,
              loading: state.undoing.contains(card.id),
              onTap: () => _undo(context)),
      ]),
    ]);
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) VerticalDivider(width: 1, color: context.palette.line),
            Expanded(child: children[i]),
          ],
        ]),
      );
}

class _Action extends StatelessWidget {
  const _Action(this.label,
      {required this.onTap, this.color, this.loading = false});

  final String label;
  final VoidCallback onTap;
  final Color? color;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.palette.primaryInk;
    return Semantics(
      button: true,
      enabled: !loading,
      child: InkWell(
        onTap: loading ? null : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: loading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg))
              : Text(label,
                  textAlign: TextAlign.center,
                  style: context.type.button.copyWith(color: fg)),
        ),
      ),
    );
  }
}
