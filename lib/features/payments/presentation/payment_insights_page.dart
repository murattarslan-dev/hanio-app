import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/expense_math.dart';
import '../logic/payment_filter.dart';
import '../../auth/logic/auth_cubit.dart';
import '../payments_module.dart';
import 'cash_accounts_page.dart' show showNewCashAccountDialog;
import 'widgets/category_manager.dart';
import 'widgets/forecast_sheet.dart';
import 'widgets/info_tip.dart';
import '../../../l10n/l10n.dart';

/// Gelir / gider KPI'lari (GET /payments/summary, TRY, nakit esasli): nereye
/// harcandi, nereden geldi, gider KDV'si ve stopaj. Sirket sahibine ayrica
/// personel (maas) dokumu ve vergi/SGK tahakkuk - odeme durumu. Hesaplar API'de.
class PaymentInsightsPage extends StatefulWidget {
  const PaymentInsightsPage(
      {super.key, this.repository, this.today, this.accountId});

  /// Verilirse yalniz bu kasa/hesabin hareketleri (kasa detayindan).
  final String? accountId;

  /// Verilmezse API'ye giden [PaymentRepository] (testte mock).
  final PaymentRepository? repository;

  /// Donem hesabi icin bugun (testte sabit).
  final DateTime? today;

  @override
  State<PaymentInsightsPage> createState() => _PaymentInsightsPageState();
}

class _PaymentInsightsPageState extends State<PaymentInsightsPage> {
  late final _repo = widget.repository ?? PaymentRepository();
  late final DateTime _today = widget.today ?? DateTime.now();
  late final _ranges = insightRanges(_today);

  /// Ayin ilk gunlerinde "Bu ay" bos olur: varsayilan gecen ay.
  late String _range = defaultInsightRange(_today);
  Map<String, dynamic>? _data;

  /// Otomatik KDV (yalniz sahip; GET /payments/vat).
  Map<String, dynamic>? _vat;

  /// Tahmini kar/vergi (owner) ve duzenli odeme tahmini: TAHMIN, toplamlara girmez.
  Map<String, dynamic>? _estimate;
  List<ForecastEntry> _forecast = const [];

  /// Kasa/hesap yoksa bos durumda once "Kasa ekle" onerilir.
  bool _noAccounts = false;

  /// Yan kartlarin hatalari (kart -> mesaj); kart yerine "Tekrar dene" cikar.
  Map<String, String> _cardErrors = const {};
  String? _error;
  bool _loading = true;

  /// Bolum gezintisi (uzun sayfa): bolum -> konum anahtari.
  final _sections = <String, GlobalKey>{
    for (final k in const [
      'summary',
      'vat',
      'estimate',
      'forecast',
      'payroll',
      'taxes'
    ])
      k: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  InsightRange get _current => _ranges.firstWhere((r) => r.key == _range);

  bool get _isOwner {
    try {
      final u = context.read<AuthCubit>().state.user;
      return u == null || u.role == 'owner';
    } catch (_) {
      return true; // kullanici bilinmiyorsa (test) kisitlama yok; API denetler
    }
  }

  /// Yan istek: hatasi kartta gosterilir, 403 (yetki yok) sessizce atlanir.
  Future<T?> _side<T>(
      String card, Future<T> f, Map<String, String> errs) async {
    try {
      return await f;
    } on DioException catch (e) {
      if (e.response?.statusCode != 403) errs[card] = apiErrorMessage(e);
    } catch (e) {
      errs[card] = apiErrorMessage(e);
    }
    return null;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = _current;
    final owner = _isOwner;
    final errs = <String, String>{};
    // Istekler paralel: en yavasi kadar bekler.
    final summaryF = _repo.summary(
        filter:
            PaymentFilter(from: r.from, to: r.to, accountId: widget.accountId));
    final vatF = owner ? _side('vat', _repo.vat(), errs) : null;
    final estF = owner && widget.accountId == null
        ? _side('estimate', _repo.taxEstimate(), errs)
        : null;
    final fcF = widget.accountId == null
        ? _side('forecast', _repo.forecast(days: 45), errs)
        : null;
    final accF = widget.accountId == null
        ? _side('accounts', _repo.cashAccounts(), errs)
        : null;
    try {
      final d = await summaryF;
      final vat = await vatF;
      final est = await estF;
      final fc = await fcF;
      final acc = await accF;
      if (!mounted) return;
      errs.remove('accounts');
      setState(() {
        _data = d;
        // Calisan (vergi ozeti yok) KDV/tahmini vergi gormez.
        _vat = d['taxes'] != null ? vat : null;
        _estimate = d['taxes'] != null ? est : null;
        _forecast = ForecastEntry.listOf(fc);
        _noAccounts = acc != null &&
            !acc.any((a) =>
                a['type'] != 'check_portfolio' && a['is_active'] != false);
        _cardErrors = d['taxes'] != null
            ? errs
            : {
                for (final e in errs.entries)
                  if (e.key == 'forecast') e.key: e.value
              };
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  void _setRange(String k) {
    if (k == _range) return;
    setState(() => _range = k);
    _load();
  }

  Future<void> _newPayment(
      {required String direction,
      String? kind,
      String? taxType,
      String? period,
      double? amount,
      String? category}) async {
    final ok = await context.pushNewPayment(
        direction: direction,
        kind: kind,
        taxType: taxType,
        period: period,
        amount: amount,
        category: category);
    if (ok == true && mounted) _load();
  }

  Future<void> _openForecast(ForecastEntry f) async {
    final changed = await showForecastSheet(context, f.toJson(),
        repository: widget.repository, onRestored: () {
      if (mounted) _load();
    });
    if (changed && mounted) _load();
  }

  Future<void> _addAccount() async {
    final ok = await showNewCashAccountDialog(context, _repo);
    if (ok == true && mounted) _load();
  }

  void _jump(String section) {
    final c = _sections[section]?.currentContext;
    if (c != null) {
      Scrollable.ensureVisible(c,
          duration: const Duration(milliseconds: 300),
          alignment: 0.02,
          curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RouteReloadListener(
        onReappear: (_) => _load(),
        // Genis ekranda kartlar ekrana yayilmasin: ortada en fazla 1100px.
        // Bolum gezintisi icin tum kartlar kurulur (eager).
        // Asagi cekip yenileme: veri korunur (ust seritte ince gosterge).
        child: RefreshIndicator(
          onRefresh: _load,
          child: Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: HanioBody(eager: true, children: [
              HanioFilterChips(
                filters: [for (final r in _ranges) HanioFilter(r.key, r.label)],
                selected: _range,
                onSelect: _setRange,
              ),
              if (_loading && d == null)
                const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()))
              else if (_error != null && d == null)
                HanioError(message: _error, onRetry: _load)
              else if (d != null) ...[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                ..._content(d),
              ],
            ]),
          )),
        ),
      ),
    );
  }

  /// Kartin hatasi: kart yerine kisa mesaj + "Tekrar dene".
  Widget _cardError(String key, String title) => HanioSectionCard(
        key: ValueKey('insight-error-$key'),
        label: title,
        child: Row(children: [
          Icon(Icons.error_outline, size: 18, color: context.palette.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(context.l10n.paymentsLoadFailed('${_cardErrors[key]}'),
                style: context.type.bodySm),
          ),
          TextButton(onPressed: _load, child: Text(context.l10n.commonRetry)),
        ]),
      );

  List<Widget> _content(Map<String, dynamic> d) {
    final p = context.palette;
    double n(dynamic v) => v is num ? v.toDouble() : (parseNum(v) ?? 0);
    final totals = Map<String, dynamic>.from((d['totals'] as Map?) ?? {});
    final ex = Map<String, dynamic>.from((d['expenses'] as Map?) ?? {});
    final payroll = d['payroll'] is Map
        ? Map<String, dynamic>.from(d['payroll'] as Map)
        : null;
    final taxes =
        d['taxes'] is Map ? Map<String, dynamic>.from(d['taxes'] as Map) : null;
    final net = n(d['net']);
    final spending = BreakdownLine.listOf(d['spending']);
    final income = BreakdownLine.listOf(d['income']);
    final empty = n(totals['in']) <= 0.005 &&
        n(totals['out']) <= 0.005 &&
        spending.isEmpty &&
        income.isEmpty;
    final owner = taxes != null;
    final hasEstimate = _estimate != null && estimateHasData(_estimate!);

    // Bolum gezintisi: yalniz gorunen bolumler.
    final nav = <(String, String)>[
      ('summary', context.l10n.paymentsInsightsNavSummary),
      if (_vat != null || _cardErrors.containsKey('vat'))
        ('vat', context.l10n.paymentsVat),
      if (hasEstimate || _cardErrors.containsKey('estimate'))
        ('estimate', context.l10n.paymentsInsightsNavEstimate),
      if (_forecast.isNotEmpty || _cardErrors.containsKey('forecast'))
        ('forecast', context.l10n.paymentsInsightsNavForecast),
      if (payroll != null) ('payroll', context.l10n.paymentsInsightsNavPayroll),
      if (taxes != null) ('taxes', context.l10n.paymentsKindTax),
    ];

    Widget anchor(String key, Widget child) =>
        KeyedSubtree(key: _sections[key], child: child);

    return [
      if (nav.length > 2)
        SingleChildScrollView(
          key: const ValueKey('insight-nav'),
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final s in nav)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  key: ValueKey('nav-${s.$1}'),
                  label: Text(s.$2),
                  onPressed: () => _jump(s.$1),
                ),
              ),
          ]),
        ),
      anchor(
        'summary',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _note(rangeCaption(_current, _today),
              info: context.l10n.paymentsInsightsRangeInfo),
          const SizedBox(height: 10),
          if (empty)
            _EmptyInsights(
              rangeLabel: _current.label,
              noAccounts: _noAccounts,
              showAll: _range != 'all',
              onAddAccount: _addAccount,
              onExpense: () => _newPayment(direction: 'out', kind: 'expense'),
              onIncome: () => _newPayment(direction: 'in'),
              onShowAll: () => _setRange('all'),
            )
          else ...[
            HanioKpiGrid(tiles: [
              HanioKpiTile(
                  label: context.l10n.paymentsSummaryIn,
                  value: money(totals['in'], currency: 'TRY'),
                  valueColor: p.primaryInk),
              HanioKpiTile(
                  label: context.l10n.paymentsSummaryOut,
                  value: money(totals['out'], currency: 'TRY'),
                  valueColor: p.danger),
              HanioKpiTile(
                  label: context.l10n.paymentsSummaryNet,
                  value: money(net, currency: 'TRY'),
                  valueColor: net < 0 ? p.danger : null),
              HanioKpiTile(
                  label: context.l10n.paymentsInsightsExpenseVat,
                  value: money(ex['vat'], currency: 'TRY')),
              if (payroll != null)
                HanioKpiTile(
                    label: context.l10n.paymentsInsightsPayrollCost,
                    value: money(payroll['employer_cost'], currency: 'TRY')),
            ]),
            const SizedBox(height: 12),
            _pairIfWide(
                _BreakdownCard(
                  key: const ValueKey('insight-spending'),
                  title: context.l10n.paymentsInsightsSpending,
                  lines: spending,
                  color: p.danger,
                  empty: context.l10n.paymentsInsightsSpendingEmpty,
                  onLine: (l) => _openBreakdown(l, 'out'),
                  action: TextButton.icon(
                    onPressed: () =>
                        _newPayment(direction: 'out', kind: 'expense'),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(context.l10n.paymentsInsightsAddExpense),
                  ),
                  footer: owner
                      ? TextButton.icon(
                          key: const ValueKey('manage-categories'),
                          onPressed: () => _manageCategories('out'),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label:
                              Text(context.l10n.paymentsInsightsEditCategories),
                        )
                      : null,
                ),
                _BreakdownCard(
                  key: const ValueKey('insight-income'),
                  title: context.l10n.paymentsInsightsIncome,
                  lines: income,
                  color: p.primary,
                  empty: context.l10n.paymentsInsightsIncomeEmpty,
                  onLine: (l) => _openBreakdown(l, 'in'),
                  footer: owner
                      ? TextButton.icon(
                          onPressed: () => _manageCategories('in'),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label:
                              Text(context.l10n.paymentsInsightsEditCategories),
                        )
                      : null,
                )),
            if (n(ex['withholding']) > 0.005) ...[
              const SizedBox(height: 10),
              _note(
                  context.l10n.paymentsInsightsWithholdingPaid(
                      money(ex['withholding'], currency: 'TRY')),
                  info: PaymentTerms.withholding(context)),
            ],
          ],
        ]),
      ),
      if (_cardErrors.containsKey('vat'))
        anchor('vat', _cardError('vat', context.l10n.paymentsVat))
      else if (_vat != null)
        anchor(
          'vat',
          _VatCard(
            vat: _vat!,
            today: _today,
            onOpen: (id) => context.goPaymentDetail(id),
            onSettings: _vatSettings,
          ),
        ),
      if (_cardErrors.containsKey('estimate'))
        anchor('estimate',
            _cardError('estimate', context.l10n.paymentsInsightsEstimateTitle))
      else if (hasEstimate)
        anchor('estimate',
            _TaxEstimateCard(data: _estimate!, onRate: _estimateRate)),
      if (_cardErrors.containsKey('forecast'))
        anchor('forecast',
            _cardError('forecast', context.l10n.paymentsInsightsForecastTitle))
      else if (_forecast.isNotEmpty)
        anchor(
            'forecast', _ForecastCard(items: _forecast, onOpen: _openForecast)),
      if (payroll != null)
        anchor(
          'payroll',
          _PayrollCard(
            payroll: payroll,
            onNew: () => _newPayment(direction: 'out', kind: 'payroll'),
            onHistory: (id, name) => context.goPaymentsFiltered(
                kind: 'payroll', employeeId: id, employeeName: name),
          ),
        ),
      if (taxes != null)
        anchor(
          'taxes',
          _TaxCard(
            taxes: taxes,
            onOpenDraft: (id) => context.goPaymentDetail(id),
            onPay: (l) => _newPayment(
                direction: 'out',
                kind: 'tax',
                taxType: l.type,
                period: l.period,
                amount: l.balance),
            onRecords: (l) => context.goPaymentsFiltered(
                kind: 'tax', taxType: l.type, period: l.period),
          ),
        ),
    ];
  }

  /// Kirilim satiri -> o gruba ait kayitlar (kategori, maas, vergi).
  void _openBreakdown(BreakdownLine l, String direction) {
    final k = l.key;
    if (k == 'payroll' || k == 'tax') {
      context.goPaymentsFiltered(kind: k);
    } else if (k.startsWith('cat:')) {
      context.goPaymentsFiltered(direction: direction, category: l.label);
    }
  }

  Future<void> _manageCategories(String direction) async {
    final changed =
        await showCategoryManager(context, repo: _repo, direction: direction);
    if (changed && mounted) _load();
  }

  Future<void> _estimateRate() async {
    final cur = (_estimate?['rate'] as num?)?.toDouble() ?? 25;
    final rate = await showDialog<double>(
      context: context,
      builder: (_) => _RateDialog(initial: cur),
    );
    if (rate == null || !mounted) return;
    try {
      final d = await _repo.saveTaxEstimateRate(rate);
      if (mounted) setState(() => _estimate = d);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  Future<void> _vatSettings() async {
    final v = _vat;
    if (v == null) return;
    final res = await showDialog<({String from, double carry})>(
      context: context,
      builder: (_) => _VatSettingsDialog(
          from: (v['from'] ?? '').toString(),
          carry: (v['opening_carry'] as num?)?.toDouble() ?? 0,
          today: _today),
    );
    if (res == null || !mounted) return;
    try {
      await _repo.saveVatSettings(from: res.from, openingCarry: res.carry);
      if (mounted) _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  /// Iki karti genis alanda yan yana, dar alanda alt alta dizer.
  Widget _pairIfWide(Widget a, Widget b) => LayoutBuilder(
        builder: (context, c) => c.maxWidth >= 860
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: 12),
                Expanded(child: b),
              ])
            : Column(children: [a, const SizedBox(height: 12), b]),
      );

  /// Tek satir aciklama; ayrinti (i) ile.
  Widget _note(String text, {String? info}) {
    final p = context.palette;
    return Row(children: [
      if (info == null) ...[
        Icon(Icons.info_outline, size: 16, color: p.ink3),
        const SizedBox(width: 6),
      ],
      Flexible(child: Text(text, style: context.type.label)),
      if (info != null) InfoTip(info),
    ]);
  }
}

/// Bu donemde hic kayit yoksa: ne yapilacagini soyleyen bos durum.
class _EmptyInsights extends StatelessWidget {
  const _EmptyInsights({
    required this.rangeLabel,
    required this.noAccounts,
    required this.showAll,
    required this.onAddAccount,
    required this.onExpense,
    required this.onIncome,
    required this.onShowAll,
  });
  final String rangeLabel;
  final bool noAccounts;
  final bool showAll;
  final VoidCallback onAddAccount;
  final VoidCallback onExpense;
  final VoidCallback onIncome;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    return HanioSectionCard(
      key: const ValueKey('insight-empty'),
      label: noAccounts
          ? context.l10n.paymentsInsightsStart
          : context.l10n.paymentsInsightsRangeEmpty(rangeLabel),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            noAccounts
                ? context.l10n.paymentsInsightsEmptyNoAccount
                : context.l10n.paymentsInsightsEmptyPeriod,
            style: context.type.bodySm),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (noAccounts)
            FilledButton.icon(
              key: const ValueKey('empty-add-account'),
              onPressed: onAddAccount,
              icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
              label: Text(context.l10n.paymentsCashAdd),
            ),
          (noAccounts ? OutlinedButton.icon : FilledButton.icon)(
            key: const ValueKey('empty-expense'),
            onPressed: onExpense,
            icon: const Icon(Icons.north_east, size: 18),
            label: Text(context.l10n.paymentsInsightsAddExpense),
          ),
          OutlinedButton.icon(
            key: const ValueKey('empty-income'),
            onPressed: onIncome,
            icon: const Icon(Icons.south_west, size: 18),
            label: Text(context.l10n.paymentsInsightsAddIncome),
          ),
          if (showAll && !noAccounts)
            TextButton(
                onPressed: onShowAll,
                child: Text(context.l10n.paymentsInsightsShowAll)),
        ]),
      ]),
    );
  }
}

/// Kirilim karti: etiket, tutar, pay (%) ve oransal cubuk.
class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({
    super.key,
    required this.title,
    required this.lines,
    required this.color,
    required this.empty,
    this.action,
    this.onLine,
    this.footer,
  });
  final String title;
  final List<BreakdownLine> lines;
  final Color color;
  final String empty;
  final Widget? action;

  /// Satira dokununca o grubun kayitlari (kategori, maas, vergi).
  final void Function(BreakdownLine)? onLine;

  /// Kartin altindaki ek eylem (kategori yonetimi).
  final Widget? footer;

  bool _tappable(BreakdownLine l) =>
      onLine != null &&
      (l.key == 'payroll' || l.key == 'tax' || l.key.startsWith('cat:'));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioSectionCard(
      label: title,
      action: action,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (lines.isEmpty)
          Text(empty, style: context.type.bodySm.copyWith(color: p.ink3))
        else
          Column(children: [
            for (final l in lines)
              InkWell(
                key: ValueKey('breakdown-${l.key}'),
                onTap: _tappable(l) ? () => onLine!(l) : null,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(l.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.type.bodySm.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: p.onSurface,
                                )),
                          ),
                          const SizedBox(width: 8),
                          _rightFlex(
                            Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                    context.l10n.paymentsInsightsShare(
                                        money(l.amount, currency: 'TRY'),
                                        l.share.toStringAsFixed(
                                            l.share % 1 == 0 ? 0 : 1)),
                                    style: context.type.bodySm.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: p.onSurface,
                                    )),
                              ),
                            ),
                          ),
                          // Dokunulabilir satir: kayitlari acar.
                          if (_tappable(l))
                            Icon(Icons.chevron_right, size: 18, color: p.ink3)
                          else
                            const SizedBox(width: 18),
                        ]),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: (l.share / 100).clamp(0.0, 1.0),
                            minHeight: 6,
                            color: color,
                            backgroundColor: p.surfaceAlt,
                          ),
                        ),
                      ]),
                ),
              ),
          ]),
        if (footer != null) ...[
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerLeft, child: footer!),
        ],
      ]),
    );
  }
}

/// Maas dokumu: toplamlar + personel bazinda (dokununca kalemler ve gecmis).
class _PayrollCard extends StatelessWidget {
  const _PayrollCard(
      {required this.payroll, required this.onNew, required this.onHistory});
  final Map<String, dynamic> payroll;
  final VoidCallback onNew;
  final void Function(String employeeId, String name) onHistory;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final emps = [
      for (final e in (payroll['by_employee'] as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
    final count = (payroll['employees'] as num?)?.toInt() ?? emps.length;
    return HanioSectionCard(
      key: const ValueKey('insight-payroll'),
      label: count > 0
          ? context.l10n.paymentsPayrollTitleCount(count)
          : context.l10n.paymentsPayrollEmployee,
      action: TextButton.icon(
        key: const ValueKey('payroll-new'),
        onPressed: onNew,
        icon: const Icon(Icons.add, size: 18),
        label: Text(context.l10n.paymentsAddPayroll),
      ),
      child: emps.isEmpty
          ? Text(context.l10n.paymentsPayrollEmpty,
              style: context.type.bodySm.copyWith(color: p.ink3))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _PayrollLines(m: payroll),
              const SizedBox(height: 8),
              Divider(height: 1, color: p.line),
              for (final e in emps)
                Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: Material(
                      type: MaterialType.transparency,
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 8),
                        title: Text(
                            (e['name'] ?? '').toString().isEmpty
                                ? context.l10n.paymentsPayrollEmployee
                                : '${e['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.body
                                .copyWith(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                            context.l10n.paymentsPayrollEmployeeLine(
                                money(e['net'], currency: 'TRY'),
                                '${e['count']}'),
                            style: context.type.label.copyWith(color: p.ink3)),
                        children: [
                          _PayrollLines(m: e),
                          if ((e['employee_id'] ?? '').toString().isNotEmpty)
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                key: ValueKey(
                                    'payroll-history-${e['employee_id']}'),
                                style: _rowButtonStyle,
                                onPressed: () => onHistory(
                                    '${e['employee_id']}',
                                    '${e['name'] ?? ''}'),
                                icon: const Icon(Icons.history, size: 18),
                                label:
                                    Text(context.l10n.paymentsPayrollHistory),
                              ),
                            ),
                        ],
                      )),
                ),
            ]),
    );
  }
}

/// Satir eylem dugmeleri: en az 40px yukseklik, 48px dokunma alani.
final _rowButtonStyle = OutlinedButton.styleFrom(
  minimumSize: const Size(64, 40),
  tapTargetSize: MaterialTapTargetSize.padded,
  padding: const EdgeInsets.symmetric(horizontal: 14),
);

class _PayrollLines extends StatelessWidget {
  const _PayrollLines({required this.m});
  final Map<String, dynamic> m;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget line(String label, dynamic v, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    style: context.type.bodySm.copyWith(
                      color: bold ? p.onSurface : p.ink2,
                      fontWeight: bold ? FontWeight.w800 : null,
                    ))),
            const SizedBox(width: 8),
            _rightFlex(
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(money(v, currency: 'TRY'),
                    style: context.type.bodySm.copyWith(
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                      color: p.onSurface,
                    )),
              ),
            ),
          ]),
        );
    return Column(children: [
      line(context.l10n.paymentsPayrollGross, m['gross']),
      line(context.l10n.paymentsPayrollSgkEmployeeShort, m['sgk_employee']),
      line(context.l10n.paymentsPayrollIncomeTax, m['income_tax']),
      line(context.l10n.paymentsPayrollStampTax, m['stamp_tax']),
      if ((m['other_deduction'] as num? ?? 0) > 0)
        line(context.l10n.paymentsPayrollOtherDeduction, m['other_deduction']),
      line(context.l10n.paymentsPayrollNet, m['net'], bold: true),
      line(context.l10n.paymentsPayrollSgkEmployerShort, m['sgk_employer']),
      line(context.l10n.paymentsPayrollEmployerTotal, m['employer_cost'],
          bold: true),
    ]);
  }
}

typedef _TaxRow = ({String period, String type, double balance});

/// Vergi/SGK: tum zamanlarin tahakkuk - odeme durumu; kalan satirda "Öde",
/// her satirda o tur + donemin kayitlari.
class _TaxCard extends StatelessWidget {
  const _TaxCard(
      {required this.taxes,
      required this.onPay,
      required this.onOpenDraft,
      required this.onRecords});
  final Map<String, dynamic> taxes;
  final void Function(_TaxRow) onPay;
  final void Function(String id) onOpenDraft;
  final void Function(_TaxRow) onRecords;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    double n(dynamic v) => v is num ? v.toDouble() : 0;
    final lines = [
      for (final e in (taxes['lines'] as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
    final due = n(taxes['due']);
    return HanioSectionCard(
      key: const ValueKey('insight-taxes'),
      label: context.l10n.paymentsTaxesTitle,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _caption(context, context.l10n.paymentsTaxesCaption,
            context.l10n.paymentsTaxesInfo(PaymentTerms.accrual(context))),
        const SizedBox(height: 6),
        // Donemden bagimsiz toplam: donem KPI'lari arasinda degil burada.
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.paymentsTaxesDue, style: context.type.caption),
          Text(money(due, currency: 'TRY'),
              key: const ValueKey('taxes-due'),
              style: context.type.title
                  .copyWith(color: due > 0.005 ? p.accentInk : p.onSurface)),
        ]),
        const SizedBox(height: 8),
        if (lines.isEmpty)
          Text(context.l10n.paymentsTaxesEmpty,
              style: context.type.bodySm.copyWith(color: p.ink3))
        else
          for (final l in lines) _line(context, l, n),
      ]),
    );
  }

  Widget _line(BuildContext context, Map<String, dynamic> l,
      double Function(dynamic) n) {
    final p = context.palette;
    final bal = n(l['balance']);
    final row = (
      period: '${l['period']}',
      type: '${l['tax_type']}',
      balance: bal,
    );
    final draft = l['draft_id'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  context.l10n.paymentsTaxLineTitle(
                      '${taxTypeLabels[l['tax_type']] ?? l['tax_type']}',
                      periodText(l['period'])),
                  style: context.type.bodySm.copyWith(
                    fontWeight: FontWeight.w700,
                    color: p.onSurface,
                  )),
              Text(
                  context.l10n.paymentsTaxLineAccrued(
                      money(l['accrued'], currency: 'TRY'),
                      money(l['paid'], currency: 'TRY')),
                  style: context.type.caption),
            ]),
          ),
          const SizedBox(width: 8),
          _rightFlex(FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
                bal > 0.005
                    ? money(bal, currency: 'TRY')
                    : bal < -0.005
                        ? context.l10n
                            .paymentsTaxOverpaid(money(-bal, currency: 'TRY'))
                        : context.l10n.paymentsTaxPaid,
                style: context.type.bodySm.copyWith(
                  fontWeight: FontWeight.w800,
                  color: bal > 0.005 ? p.accentInk : p.primaryInk,
                )),
          )),
        ]),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                if (n(l['paid']) > 0.005)
                  OutlinedButton(
                    key:
                        ValueKey('tax-records-${l['tax_type']}-${l['period']}'),
                    style: _rowButtonStyle,
                    onPressed: () => onRecords(row),
                    child: Text(context.l10n.paymentsTaxRecords),
                  ),
                if (bal > 0.005)
                  FilledButton(
                    key: ValueKey('pay-${l['tax_type']}-${l['period']}'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 40),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: () =>
                        draft != null ? onOpenDraft('$draft') : onPay(row),
                    child: Text(draft != null
                        ? context.l10n.paymentsConfirmDraft
                        : context.l10n.paymentsPay),
                  ),
              ]),
        ),
      ]),
    );
  }
}

/// Otomatik KDV: aylik hesaplanan / indirilecek / devreden ve odeme durumu.
/// Kapanmis ayin kalani taslak odemedir; "Taslağı onayla" detayini acar.
class _VatCard extends StatelessWidget {
  const _VatCard(
      {required this.vat,
      required this.today,
      required this.onOpen,
      required this.onSettings});
  final Map<String, dynamic> vat;
  final DateTime today;
  final void Function(String id) onOpen;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    double n(dynamic v) => v is num ? v.toDouble() : 0;
    final totals = Map<String, dynamic>.from((vat['totals'] as Map?) ?? {});
    final periods = [
      for (final e in (vat['periods'] as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ].take(6).toList();
    final any = vatHasData(vat);
    return HanioSectionCard(
      key: const ValueKey('insight-vat'),
      label: context.l10n.paymentsVatTitle,
      action: TextButton(
          key: const ValueKey('vat-settings'),
          onPressed: onSettings,
          child: Text(context.l10n.paymentsSettings)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _caption(
            context,
            context.l10n.paymentsVatCaption(periodText(vat['from'])),
            context.l10n.paymentsVatInfo(PaymentTerms.carry(context))),
        const SizedBox(height: 10),
        if (!any)
          Text(context.l10n.paymentsVatEmpty,
              style: context.type.bodySm.copyWith(color: p.ink3))
        else ...[
          Wrap(spacing: 16, runSpacing: 6, children: [
            _kv(
                context,
                context.l10n.paymentsVatRemaining,
                money(totals['remaining'], currency: 'TRY'),
                n(totals['remaining']) > 0.005 ? p.accentInk : p.primaryInk),
            _kv(context, context.l10n.paymentsVatPaid,
                money(totals['paid'], currency: 'TRY'), p.onSurface),
          ]),
          const SizedBox(height: 6),
          for (final v in periods) _period(context, v),
        ],
      ]),
    );
  }

  Widget _kv(BuildContext context, String k, String v, Color c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(k, style: context.type.caption),
      Text(v, style: context.type.title.copyWith(color: c)),
    ]);
  }

  Widget _period(BuildContext context, Map<String, dynamic> v) {
    final p = context.palette;
    final st = vatPeriodStatus(v, today);
    final color = switch (st.tone) {
      VatTone.overdue => p.danger,
      VatTone.due => p.accentInk,
      VatTone.paid => p.primaryInk,
      _ => p.ink2,
    };
    final draft = v['draft_id'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(periodText(v['period']),
                  style: context.type.bodySm.copyWith(
                    fontWeight: FontWeight.w700,
                    color: p.onSurface,
                  )),
              Text(st.label,
                  key: ValueKey('vat-status-${v['period']}'),
                  style: context.type.label.copyWith(color: color)),
              Text(
                  context.l10n.paymentsVatPeriodLine(
                      money(v['output'], currency: 'TRY'),
                      money(v['input'], currency: 'TRY'),
                      (v['carry_in'] as num? ?? 0) > 0.005
                          ? context.l10n.paymentsVatCarryPart(
                              money(v['carry_in'], currency: 'TRY'))
                          : ''),
                  style: context.type.caption),
            ]),
          ),
          const SizedBox(width: 8),
          _rightFlex(FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(money(st.amount, currency: 'TRY'),
                style: context.type.bodySm.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                )),
          )),
        ]),
        if (draft != null && st.remaining > 0.005)
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: ValueKey('vat-confirm-${v['period']}'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 40),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => onOpen('$draft'),
              child: Text(context.l10n.paymentsConfirmDraft),
            ),
          ),
      ]),
    );
  }
}

/// KDV takip baslangici ve o ayin devreden KDV'si.
class _VatSettingsDialog extends StatefulWidget {
  const _VatSettingsDialog(
      {required this.from, required this.carry, required this.today});
  final String from;
  final double carry;
  final DateTime today;

  @override
  State<_VatSettingsDialog> createState() => _VatSettingsDialogState();
}

class _VatSettingsDialogState extends State<_VatSettingsDialog> {
  late DateTime _from = _parse(widget.from) ??
      DateTime(widget.today.year, widget.today.month - 1);
  late final _carryC = TextEditingController(text: numToInput(widget.carry));
  String? _carryError;

  static DateTime? _parse(String s) {
    if (s.length < 7) return null;
    final y = int.tryParse(s.substring(0, 4));
    final m = int.tryParse(s.substring(5, 7));
    return y == null || m == null ? null : DateTime(y, m);
  }

  @override
  void dispose() {
    _carryC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = {
      for (var i = 0; i < 24; i++)
        DateTime(widget.today.year, widget.today.month - i),
      _from,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return AlertDialog(
      title: Text(context.l10n.paymentsVatSettingsTitle),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<DateTime>(
            key: const ValueKey('vat-from'),
            initialValue: _from,
            isExpanded: true,
            decoration: InputDecoration(
                labelText: context.l10n.paymentsVatStartMonth,
                helperText: context.l10n.paymentsVatStartHelper),
            items: [
              for (final d in options)
                DropdownMenuItem(value: d, child: Text(periodLabel(d))),
            ],
            onChanged: (v) => setState(() => _from = v ?? _from),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('vat-carry'),
            controller: _carryC,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            inputFormatters: [ThousandsInputFormatter()],
            onChanged: (_) {
              if (_carryError != null) setState(() => _carryError = null);
            },
            decoration: InputDecoration(
                labelText: context.l10n.paymentsVatOpeningCarry,
                suffixText: 'TRY',
                errorText: _carryError,
                helperMaxLines: 2,
                helperText: context.l10n.paymentsVatOpeningCarryHelper),
          ),
        ])),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonCancelForm)),
        FilledButton(
            key: const ValueKey('vat-settings-save'),
            onPressed: () {
              final err = amountText(_carryC.text);
              if (err != null) return setState(() => _carryError = err);
              Navigator.pop(context, (
                from: periodParam(_from),
                carry: double.tryParse(unformatInput(_carryC.text)) ?? 0,
              ));
            },
            child: Text(context.l10n.commonSave)),
      ],
    );
  }
}

/// Kart aciklamasi: tek satir ozet + (i) ile ayrinti (uzun paragraf yerine).
Widget _caption(BuildContext context, String short, String info) {
  return Row(children: [
    Flexible(
        child: Text(short,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.label)),
    InfoTip(info),
  ]);
}

/// Satir sonundaki tutar blogu: kalan alani alir ama saga yaslanir.
Widget _rightFlex(Widget child) =>
    Flexible(child: Align(alignment: Alignment.centerRight, child: child));

/// "Tahmin" rozeti: bu kartlardaki tutarlar kayit degildir, toplamlara girmez.
Widget _estimateChip(BuildContext context) =>
    HanioChip(context.l10n.paymentsForecastChip,
        tone: HanioTone.amber, icon: Icons.auto_graph);

/// Ceyreklik tahmini kar ve gelir/kurumlar vergisi (GET /payments/tax-estimate).
class _TaxEstimateCard extends StatelessWidget {
  const _TaxEstimateCard({required this.data, required this.onRate});
  final Map<String, dynamic> data;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    double n(dynamic v) => v is num ? v.toDouble() : 0;
    final qs = [
      for (final e in (data['quarters'] as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
    final totals = Map<String, dynamic>.from((data['totals'] as Map?) ?? {});
    String day(dynamic v) => dayText(v);

    return HanioSectionCard(
      key: const ValueKey('insight-estimate'),
      label: context.l10n.paymentsEstimateTitleYear('${data['year'] ?? ''}'),
      action: TextButton(
          key: const ValueKey('estimate-settings'),
          onPressed: onRate,
          child: Text(
              context.l10n.paymentsEstimateRate(numToInput(n(data['rate']))))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _estimateChip(context),
          const SizedBox(width: 8),
          Expanded(
            child: _caption(context, context.l10n.paymentsEstimateCaption,
                context.l10n.paymentsEstimateInfo),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 18, runSpacing: 6, children: [
          _kv(
              context,
              context.l10n.paymentsEstimateProfit,
              money(totals['profit'], currency: 'TRY'),
              n(totals['profit']) < 0 ? p.danger : p.onSurface),
          _kv(context, context.l10n.paymentsEstimateTax,
              money(totals['tax'], currency: 'TRY'), p.accentInk),
        ]),
        const SizedBox(height: 6),
        for (final q in qs)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${q['label']}${q['closed'] == true ? '' : context.l10n.paymentsEstimateOngoing}',
                          style: context.type.bodySm.copyWith(
                            fontWeight: FontWeight.w700,
                            color: p.onSurface,
                          )),
                      Text(
                          context.l10n.paymentsEstimateQuarterLine(
                              money(q['income'], currency: 'TRY'),
                              money(q['cost'], currency: 'TRY'),
                              money(q['profit'], currency: 'TRY')),
                          style: context.type.caption),
                    ]),
              ),
              const SizedBox(width: 8),
              _rightFlex(
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(money(q['tax'], currency: 'TRY'),
                      style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w800,
                        color: n(q['tax']) > 0.005 ? p.accentInk : p.onSurface,
                      )),
                ),
                Text(
                    q['annual'] == true
                        ? context.l10n
                            .paymentsEstimateAnnualDue(day(q['due_date']))
                        : context.l10n
                            .paymentsEstimateLastDay(day(q['due_date'])),
                    style: context.type.micro),
              ])),
            ]),
          ),
      ]),
    );
  }

  Widget _kv(BuildContext context, String k, String v, Color c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(k, style: context.type.caption),
      Text(v, style: context.type.title.copyWith(color: c)),
    ]);
  }
}

/// Yaklasan duzenli odeme/tahsilatlar (son 6 aydan tahmin; kayit degil).
class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.items, required this.onOpen});
  final List<ForecastEntry> items;
  final void Function(ForecastEntry) onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioSectionCard(
      key: const ValueKey('insight-forecast'),
      label: context.l10n.paymentsForecastCardTitle,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _estimateChip(context),
          const SizedBox(width: 8),
          Expanded(
            child: _caption(context, context.l10n.paymentsForecastCardCaption,
                context.l10n.paymentsForecastCardInfo),
          ),
        ]),
        const SizedBox(height: 6),
        for (final f in items.take(12))
          InkWell(
            key: ValueKey('forecast-${f.label}-${f.shortDate}'),
            onTap: () => onOpen(f),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                SizedBox(
                  width: 54,
                  child: Text(f.shortDate,
                      style: context.type.label
                          .copyWith(fontWeight: FontWeight.w800)),
                ),
                Icon(f.incoming ? Icons.south_west : Icons.north_east,
                    size: 16, color: f.incoming ? p.primaryInk : p.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(f.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySm.copyWith(color: p.onSurface)),
                ),
                const SizedBox(width: 8),
                _rightFlex(FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                      '≈ ${f.incoming ? '' : '−'}${money(f.amount, currency: 'TRY')}',
                      style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w700,
                        fontStyle: FontStyle.italic,
                      )),
                )),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Tahmini vergi orani penceresi (denetleyiciyi kendisi yonetir).
class _RateDialog extends StatefulWidget {
  const _RateDialog({required this.initial});
  final double initial;

  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  late final _c = TextEditingController(text: numToInput(widget.initial));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String? _error;

  void _save() {
    // 0-100 arasi, bos olamaz (alan altinda hata).
    final err = percentText(_c.text, required: true);
    if (err != null) return setState(() => _error = err);
    Navigator.pop(context, parseNum(_c.text));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.l10n.paymentsEstimateRateTitle),
        content: TextField(
          key: const ValueKey('estimate-rate'),
          controller: _c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
              suffixText: '%',
              errorText: _error,
              helperMaxLines: 2,
              helperText: context.l10n.paymentsEstimateRateHelper),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.commonCancelForm)),
          FilledButton(
              key: const ValueKey('estimate-rate-save'),
              onPressed: _save,
              child: Text(context.l10n.commonSave)),
        ],
      );
}
