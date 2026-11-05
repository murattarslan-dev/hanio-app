import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../logic/expense_math.dart' show paymentPartyLabel;
import '../logic/payment_filter_labels.dart';
import '../logic/payment_filter.dart';
import '../logic/payment_list_cubit.dart';
import '../logic/payment_rules.dart';
import '../payments_module.dart';
import 'widgets/info_tip.dart';
import 'widgets/inline_retry.dart';
import 'widgets/payment_filter_sheet.dart';
import 'widgets/payment_summary_card.dart';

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
  const PaymentsListPage(
      {super.key, this.repository, this.initialFilter = const PaymentFilter()});

  /// Verilmezse API'ye giden [PaymentRepository] (testte mock).
  final PaymentRepository? repository;

  /// Rota sorgusundan gelen filtre (KPI ekranindaki satirlardan).
  final PaymentFilter initialFilter;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentListCubit(repository ?? PaymentRepository(),
          initialFilter: initialFilter),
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

Future<void> _openFilter(BuildContext context) async {
  final cubit = context.read<PaymentListCubit>();
  final f = await showPaymentFilterSheet(context, cubit.state.filter);
  if (f != null) cubit.setFilter(f);
}

String _summaryTitle(PaymentListCubit c) {
  if (c.summaryIsToday) return 'Gün sonu · bugün';
  final f = c.state.filter;
  String d(DateTime? x) => x == null
      ? '…'
      : '${x.day.toString().padLeft(2, '0')}.${x.month.toString().padLeft(2, '0')}';
  return 'Dönem özeti · ${d(f.from)} – ${d(f.to)}';
}

// ------------------------------------------------------------- filtreler

/// Arama kutusu: kod / cari adi / referans no (sunucuda, gecikmeli).
class _SearchBox extends StatefulWidget {
  const _SearchBox();
  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _c = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _apply(String v) {
    final cubit = context.read<PaymentListCubit>();
    cubit.setFilter(cubit.state.filter.copyWith(q: v));
  }

  void _onChanged(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _apply(v));
  }

  /// Filtre disaridan temizlenince (bos durum, "Temizle") kutu da bosalsin.
  void _sync(BuildContext context, PaymentListState s) {
    if (_debounce?.isActive ?? false) return;
    if (_c.text.trim() == s.filter.q.trim()) return;
    _c.text = s.filter.q;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocListener<PaymentListCubit, PaymentListState>(
      listenWhen: (a, b) => a.filter.q != b.filter.q,
      listener: _sync,
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          key: const ValueKey('payment-search'),
          controller: _c,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: (v) {
            _debounce?.cancel();
            _apply(v);
          },
          decoration: InputDecoration(
            hintText: 'Kod, cari adı veya referans ara',
            prefixIcon: Icon(Icons.search, size: 20, color: p.ink3),
            suffixIcon: _c.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Temizle',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _debounce?.cancel();
                      _c.clear();
                      setState(() {});
                      _apply('');
                    }),
            isDense: true,
            filled: true,
            fillColor: p.surface,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.line)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.line)),
          ),
        ),
      ),
    );
  }
}

/// Hizli cipler: yon, acikta kalan, iptal edilen + "Filtre" paneli.
/// Gelir/Gider ekranindan gelen ozel filtre (kategori, personel, vergi turu,
/// donem): ne gosterildigi acikca yazilir, tek dokunusla temizlenir.
class _ActiveFilterBar extends StatelessWidget {
  const _ActiveFilterBar();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cubit = context.watch<PaymentListCubit>();
    final f = cubit.state.filter;
    final parts = activeFilterLabels(f);
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('active-filter'),
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(Icons.filter_alt_outlined, size: 16, color: p.ink3),
        const SizedBox(width: 6),
        Expanded(
          child: Text(parts.join(' · '),
              style: TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w700, color: p.ink2)),
        ),
        TextButton(
          onPressed: () => cubit.setFilter(PaymentFilter(q: f.q)),
          child: const Text('Temizle'),
        ),
      ]),
    );
  }
}

class _QuickChips extends StatelessWidget {
  const _QuickChips();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = context.select((PaymentListCubit c) => c.state.filter);
    final cubit = context.read<PaymentListCubit>();
    Widget chip(String label, bool on, PaymentFilter Function() next,
        {String? tooltip}) {
      final c = ChoiceChip(
          label: Text(label),
          selected: on,
          onSelected: (_) => cubit.setFilter(next()));
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: tooltip == null ? c : Tooltip(message: tooltip, child: c),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        OutlinedButton.icon(
            onPressed: () => _openFilter(context),
            icon: Badge(
                isLabelVisible: f.method != null ||
                    f.from != null ||
                    f.to != null ||
                    (f.status != null && f.status != 'cancelled') ||
                    (f.expenseKind != null && f.expenseKind != 'any') ||
                    f.category != null ||
                    f.employeeId != null ||
                    f.taxType != null ||
                    f.period != null,
                smallSize: 8,
                child: const Icon(Icons.tune, size: 18)),
            label: const Text('Filtre')),
        const SizedBox(width: 10),
        Container(width: 1, height: 24, color: p.line2),
        const SizedBox(width: 10),
        chip('Tümü', f.direction == null,
            () => f.copyWith(direction: () => null)),
        chip(
            'Tahsilat',
            f.direction == 'in',
            () =>
                f.copyWith(direction: () => f.direction == 'in' ? null : 'in')),
        chip(
            'Ödeme',
            f.direction == 'out',
            () => f.copyWith(
                direction: () => f.direction == 'out' ? null : 'out')),
        Container(width: 1, height: 24, color: p.line2),
        const SizedBox(width: 8),
        chip(
            'Giderler',
            f.expenseKind == 'any',
            () => f.copyWith(
                expenseKind: () => f.expenseKind == 'any' ? null : 'any')),
        chip('Açıkta kalan', f.unallocated,
            () => f.copyWith(unallocated: !f.unallocated),
            tooltip: PaymentTerms.unallocated),
        chip(
            'İptal edilen',
            f.status == 'cancelled',
            () => f.copyWith(
                status: () => f.status == 'cancelled' ? null : 'cancelled')),
      ]),
    );
  }
}

// ------------------------------------------------------------- satir

/// Satir rozetleri: acikta kalan tutar, iptal/karsiliksiz.
List<Widget> _badges(Map<String, dynamic> m) => [
      if (hasUnallocated(m))
        Tooltip(
          message: PaymentTerms.unallocated,
          child: HanioChip(
              'Açıkta ${money(m['unallocated_amount'], currency: (m['currency'] ?? 'TRY').toString())}',
              tone: HanioTone.amber),
        ),
      if (isDraft(m))
        const HanioChip('Taslak · onay bekliyor', tone: HanioTone.amber),
      if (((m['attachment_count'] as num?) ?? 0) > 0)
        HanioChip('${m['attachment_count']} belge',
            icon: Icons.attach_file, tone: HanioTone.neutral),
      if (isVoided(m))
        HanioChip(m['status'] == 'bounced' ? 'Karşılıksız' : 'İptal',
            tone: HanioTone.danger),
    ];

TextStyle _amountStyle(AppPalette p, Map<String, dynamic> m, double size) =>
    TextStyle(
      fontWeight: FontWeight.w800,
      fontSize: size,
      color: isVoided(m) ? p.ink3 : p.onSurface,
      decoration: isVoided(m) ? TextDecoration.lineThrough : null,
    );

String _signedAmount(Map<String, dynamic> m) {
  final s = money(m['amount'], currency: (m['currency'] ?? '').toString());
  return m['direction'] == 'out' ? '−$s' : s;
}

// ------------------------------------------------------------- DESKTOP

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Kabuk disinda da (test/onizleme) calissin: cipler Material ister.
    return Material(
      type: MaterialType.transparency,
      child: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
              color: p.surface,
              border: Border(bottom: BorderSide(color: p.line))),
          child: LayoutBuilder(builder: (context, c) {
            // Dar pencerede (sidebar + 900-1100px) ikincil dugmeler yalniz
            // ikon olur; baslik ve "Yeni tahsilat" yer kaybetmez.
            final compact = c.maxWidth < 760;
            Widget link(String label, IconData icon, VoidCallback onTap) =>
                compact
                    ? IconButton.outlined(
                        tooltip: label, onPressed: onTap, icon: Icon(icon))
                    : OutlinedButton.icon(
                        onPressed: onTap, icon: Icon(icon), label: Text(label));
            return Row(children: [
              Text('Tahsilat',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: p.onSurface, fontWeight: FontWeight.w800)),
              const SizedBox(width: 6),
              Flexible(
                child: BlocBuilder<PaymentListCubit, PaymentListState>(
                    builder: (_, s) => Text('· ${s.total} kayıt',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.ink3, fontSize: 12))),
              ),
              const SizedBox(width: 12),
              // Dugmeler sigmazsa ikinci satira iner, tasmaz.
              Expanded(
                flex: 3,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    link('Gelir / Gider', Icons.insights_outlined,
                        () => context.goPaymentInsights()),
                    link('Tahsilat takibi', Icons.event_note_outlined,
                        () => context.goCollections()),
                    link('Çek/Senet', Icons.description_outlined,
                        () => context.goChecks()),
                    link('Kasalar', Icons.account_balance_wallet_outlined,
                        () => context.goCashAccounts()),
                    compact
                        ? IconButton.filled(
                            tooltip: 'Yeni kayıt',
                            onPressed: () => _openCreate(context),
                            icon: const Icon(Icons.add))
                        : FilledButton.icon(
                            onPressed: () => _openCreate(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Yeni kayıt')),
                  ],
                ),
              ),
            ]);
          }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: LayoutBuilder(builder: (context, c) {
            const filters = Column(children: [
              _SearchBox(),
              SizedBox(height: 10),
              Align(alignment: Alignment.centerLeft, child: _QuickChips()),
              _ActiveFilterBar(),
            ]);
            final summary = BlocBuilder<PaymentListCubit, PaymentListState>(
              buildWhen: (a, b) =>
                  a.summary != b.summary || a.summaryError != b.summaryError,
              builder: (context, s) => s.summaryError != null
                  ? _summaryError(context, s.summaryError!)
                  : s.summary == null
                      ? const SizedBox.shrink()
                      : PaymentSummaryCard(
                          summary: s.summary!,
                          title:
                              _summaryTitle(context.read<PaymentListCubit>())),
            );
            // Ozet karti ~360px'ten dar olunca tutarlar okunmuyor: alt alta.
            if (c.maxWidth < 900) {
              return Column(children: [
                filters,
                const SizedBox(height: 10),
                summary,
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Expanded(flex: 3, child: filters),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: summary),
            ]);
          }),
        ),
        const Expanded(child: _Table()),
        const _Pager(compact: false),
      ]),
    );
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
        return LayoutBuilder(builder: (context, c) {
          // Dar tabloda yontem (ikon zaten gosterir) ve kaydeden gizlenir.
          final compact = c.maxWidth < 860;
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
                    head('KOD', 2),
                    head('CARİ', 4),
                    if (!compact) head('YÖNTEM', 2),
                    head('TARİH', 2),
                    if (!compact) head('KAYDEDEN', 2),
                    head('TUTAR', 3, r: true),
                    const SizedBox(width: 34)
                  ]),
                ),
                Expanded(
                  child: state.items.isEmpty
                      ? _empty(context, state.filter)
                      : ListView.separated(
                          itemCount: state.items.length,
                          separatorBuilder: (_, __) =>
                              Divider(height: 1, color: p.line),
                          itemBuilder: (_, i) =>
                              _row(context, state.items[i], compact: compact)),
                ),
              ]),
            ),
          );
        });
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> m,
      {required bool compact}) {
    final p = context.palette;
    final method = (m['method'] ?? '').toString();
    final cust = paymentPartyLabel(m);
    return InkWell(
      onTap: () => context.goPaymentDetail('${m['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 2,
              child: Text(paymentTitle(m),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: p.primaryInk))),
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
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(cust.isEmpty ? '—' : cust,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: p.onSurface)),
                      if (_badges(m).isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Wrap(spacing: 4, runSpacing: 4, children: _badges(m)),
                      ],
                    ])),
              ])),
          if (!compact)
            Expanded(
                flex: 2,
                child: Text(paymentMethodLabels[method] ?? method,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: p.ink2))),
          Expanded(
              flex: 2,
              child: Text(dayText(m['received_at']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.ink3))),
          if (!compact)
            Expanded(
                flex: 2,
                child: Text((m['user_name'] ?? '—').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: p.ink3))),
          Expanded(
              flex: 3,
              // Buyuk tutar alt satira kaymasin, sigmazsa kuculsun.
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child:
                      Text(_signedAmount(m), style: _amountStyle(p, m, 14)))),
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
          // Kisayollar etiketli (yalniz ikon anlasilmiyordu); sigmazsa kayar.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(children: [
              for (final (label, icon, go) in [
                (
                  'Gelir / Gider',
                  Icons.insights_outlined,
                  () => context.goPaymentInsights()
                ),
                (
                  'Takip',
                  Icons.event_note_outlined,
                  () => context.goCollections()
                ),
                (
                  'Çek/Senet',
                  Icons.description_outlined,
                  () => context.goChecks()
                ),
                (
                  'Kasalar',
                  Icons.account_balance_wallet_outlined,
                  () => context.goCashAccounts()
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: Icon(icon, size: 18),
                    label: Text(label),
                    onPressed: go,
                  ),
                ),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: _SearchBox(),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: _QuickChips(),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: _ActiveFilterBar(),
          ),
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
    final cubit = context.read<PaymentListCubit>();
    return BlocBuilder<PaymentListCubit, PaymentListState>(
      builder: (context, state) {
        if (state.status == PaymentListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        // Asagi cekip yenileme: bos/hata durumunda da kaydirilabilir.
        Widget refresh(Widget child) =>
            RefreshIndicator(onRefresh: cubit.load, child: child);
        if (state.status == PaymentListStatus.error) {
          return refresh(ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 116),
            children: [_errBox(context, state.error)],
          ));
        }
        final summary = state.summary;
        final head = <Widget>[
          if (state.summaryError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _summaryError(context, state.summaryError!),
            )
          else if (summary != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PaymentSummaryCard(
                  summary: summary,
                  title: _summaryTitle(context.read<PaymentListCubit>())),
            ),
        ];
        if (state.items.isEmpty) {
          return refresh(ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
            children: [...head, _empty(context, state.filter)],
          ));
        }
        return refresh(ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
          itemCount: head.length + state.items.length + 1,
          // Son oge: sayfalayici (sabit alt cubuk degil; hub'in altinda kalmaz).
          itemBuilder: (_, i) {
            if (i < head.length) return head[i];
            final j = i - head.length;
            return j == state.items.length
                ? const _Pager(compact: true)
                : _card(context, state.items[j]);
          },
        ));
      },
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> m) {
    final p = context.palette;
    final method = (m['method'] ?? '').toString();
    final cust = paymentPartyLabel(m);
    final title = cust.isEmpty ? (paymentMethodLabels[method] ?? method) : cust;
    final date = dayText(m['received_at']);
    final user = (m['user_name'] ?? '').toString();
    final badges = _badges(m);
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
            child: Column(children: [
              LayoutBuilder(
                  builder: (context, c) => Row(children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                              color: isVoided(m) ? p.surfaceAlt : p.accentBg,
                              borderRadius: BorderRadius.circular(13)),
                          alignment: Alignment.center,
                          child: Icon(
                              paymentMethodIcons[method] ??
                                  Icons.payments_outlined,
                              color: isVoided(m) ? p.ink3 : p.accentInk,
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
                                    [
                                      paymentTitle(m),
                                      paymentMethodLabels[method] ?? method,
                                      if (date.isNotEmpty) date,
                                      if (user.isNotEmpty) user,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12.5, color: p.ink3)),
                              ]),
                        ),
                        const SizedBox(width: 10),
                        // Uzun tutar cari adini sifira sikistirmasin.
                        ConstrainedBox(
                          constraints:
                              BoxConstraints(maxWidth: c.maxWidth * 0.42),
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(_signedAmount(m),
                                  style: _amountStyle(p, m, 16))),
                        ),
                      ])),
              // Rozetler tam genislikte (dar ekranda tutara sikismasin).
              if (badges.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 61, top: 6),
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(spacing: 4, runSpacing: 4, children: badges)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- shared

/// Bos liste: filtre/arama varsa "Filtreleri temizle", yoksa ilk kayit CTA'si.
/// Liste tahsilat ve odemeleri birlikte gosterir: metin yone gore.
Widget _empty(BuildContext context, PaymentFilter f) {
  final filtered = f.activeCount > 0 || f.q.trim().isNotEmpty;
  return Padding(
    padding: const EdgeInsets.only(top: 12),
    child: filtered
        ? HanioNoResults(
            onClear: () => context
                .read<PaymentListCubit>()
                .setFilter(const PaymentFilter()))
        : HanioEmptyState(
            icon: Icons.payments_outlined,
            title: 'Henüz kayıt yok',
            subtitle: 'Tahsilat ve ödemeler burada listelenir.',
            action: FilledButton.icon(
                onPressed: () => _openCreate(context),
                icon: const Icon(Icons.add),
                label: const Text('Yeni kayıt')),
          ),
  );
}

Widget _errBox(BuildContext context, String? err) => HanioError(
    message: err, onRetry: () => context.read<PaymentListCubit>().load());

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

/// Ozet karti yuklenemedi: liste calisir, kartin yerinde hata + "Tekrar dene".
Widget _summaryError(BuildContext context, String error) => InlineRetry(
      key: const ValueKey('payment-summary-error'),
      message: 'Özet yüklenemedi. $error',
      onRetry: () => context.read<PaymentListCubit>().retrySummary(),
    );
