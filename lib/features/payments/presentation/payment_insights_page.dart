import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/expense_math.dart';
import '../logic/payment_filter.dart';
import '../payments_module.dart';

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
  late final _ranges = insightRanges(widget.today ?? DateTime.now());
  String _range = 'month';
  Map<String, dynamic>? _data;

  /// Otomatik KDV (yalniz sahip; GET /payments/vat).
  Map<String, dynamic>? _vat;

  /// Tahmini kar/vergi (owner) ve duzenli odeme tahmini: TAHMIN, toplamlara girmez.
  Map<String, dynamic>? _estimate;
  List<ForecastEntry> _forecast = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  InsightRange get _current => _ranges.firstWhere((r) => r.key == _range);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = _current;
      final d = await _repo.summary(
          filter: PaymentFilter(
              from: r.from, to: r.to, accountId: widget.accountId));
      Map<String, dynamic>? vat;
      if (d['taxes'] != null) {
        try {
          vat = await _repo.vat();
        } catch (_) {}
      }
      Map<String, dynamic>? estimate;
      if (d['taxes'] != null) {
        try {
          estimate = await _repo.taxEstimate();
        } catch (_) {}
      }
      var forecast = const <ForecastEntry>[];
      if (widget.accountId == null) {
        try {
          forecast = ForecastEntry.listOf(await _repo.forecast(days: 45));
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _data = d;
        _vat = vat;
        _estimate = estimate;
        _forecast = forecast;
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

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RouteReloadListener(
        onReappear: (_) => _load(),
        // Genis ekranda kartlar ekrana yayilmasin: ortada en fazla 1100px.
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: HanioBody(children: [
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
    );
  }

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
    return [
      HanioKpiGrid(tiles: [
        HanioKpiTile(
            label: 'Giriş',
            value: money(totals['in'], currency: 'TRY'),
            valueColor: p.primaryInk),
        HanioKpiTile(
            label: 'Çıkış',
            value: money(totals['out'], currency: 'TRY'),
            valueColor: p.danger),
        HanioKpiTile(
            label: 'Net',
            value: money(net, currency: 'TRY'),
            valueColor: net < 0 ? p.danger : null),
        HanioKpiTile(
            label: 'Gider KDV\'si (indirilecek)',
            value: money(ex['vat'], currency: 'TRY')),
        if (payroll != null)
          HanioKpiTile(
              label: 'Personel maliyeti',
              value: money(payroll['employer_cost'], currency: 'TRY')),
        if (taxes != null)
          HanioKpiTile(
              label: 'Ödenecek vergi / SGK',
              value: money(taxes['due'], currency: 'TRY'),
              valueColor: n(taxes['due']) > 0.005 ? p.accentInk : null),
      ]),
      _pairIfWide(
          _BreakdownCard(
            key: const ValueKey('insight-spending'),
            title: 'Nereye harcandı',
            lines: BreakdownLine.listOf(d['spending']),
            color: p.danger,
            empty: 'Bu dönemde para çıkışı yok.',
            action: TextButton.icon(
              onPressed: () => _newPayment(direction: 'out', kind: 'expense'),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Gider gir'),
            ),
          ),
          _BreakdownCard(
            key: const ValueKey('insight-income'),
            title: 'Nereden geldi',
            lines: BreakdownLine.listOf(d['income']),
            color: p.primary,
            empty: 'Bu dönemde para girişi yok.',
          )),
      if (n(ex['withholding']) > 0.005)
        _note(
            'Bu dönemde ödenen stopaj: ${money(ex['withholding'], currency: 'TRY')} (gelir vergisi tahakkuku; muhtasarla ödenir).'),
      if (_vat != null)
        _VatCard(
          vat: _vat!,
          onOpen: (id) => context.goPaymentDetail(id),
          onSettings: _vatSettings,
        ),
      if (_estimate != null)
        _TaxEstimateCard(data: _estimate!, onRate: _estimateRate),
      if (_forecast.isNotEmpty)
        _ForecastCard(
          items: _forecast,
          onOpen: (f) => _newPayment(
            direction: f.direction,
            kind: f.formKind == 'partner' ? null : f.formKind,
            taxType: f.taxType,
            amount: f.amount,
            category: f.category,
          ),
        ),
      if (payroll != null) _PayrollCard(payroll: payroll),
      if (taxes != null)
        _TaxCard(
          taxes: taxes,
          onOpenDraft: (id) => context.goPaymentDetail(id),
          onPay: (l) => _newPayment(
              direction: 'out',
              kind: 'tax',
              taxType: l.type,
              period: l.period,
              amount: l.balance),
        ),
    ];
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
          today: widget.today ?? DateTime.now()),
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

  Widget _note(String text) {
    final p = context.palette;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(Icons.info_outline, size: 16, color: p.ink3),
      const SizedBox(width: 6),
      Expanded(
          child: Text(text, style: TextStyle(fontSize: 12.5, color: p.ink3))),
    ]);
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
  });
  final String title;
  final List<BreakdownLine> lines;
  final Color color;
  final String empty;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioSectionCard(
      label: title,
      action: action,
      child: lines.isEmpty
          ? Text(empty, style: TextStyle(fontSize: 13.5, color: p.ink3))
          : Column(children: [
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(l.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.onSurface)),
                          ),
                          const SizedBox(width: 8),
                          _rightFlex(
                            Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                    '${money(l.amount, currency: 'TRY')}  ·  %${l.share.toStringAsFixed(l.share % 1 == 0 ? 0 : 1)}',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: p.onSurface)),
                              ),
                            ),
                          ),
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
            ]),
    );
  }
}

/// Maas dokumu: toplamlar + personel bazinda (dokununca kalemler).
class _PayrollCard extends StatelessWidget {
  const _PayrollCard({required this.payroll});
  final Map<String, dynamic> payroll;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final emps = [
      for (final e in (payroll['by_employee'] as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
    return HanioSectionCard(
      key: const ValueKey('insight-payroll'),
      label: 'Personel · ${payroll['employees'] ?? 0} kişi',
      child: emps.isEmpty
          ? Text('Bu dönemde maaş ödemesi yok.',
              style: TextStyle(fontSize: 13.5, color: p.ink3))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _PayrollLines(m: payroll),
              const SizedBox(height: 8),
              Divider(height: 1, color: p.line),
              for (final e in emps)
                Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    title: Text(
                        (e['name'] ?? '').toString().isEmpty
                            ? 'Personel'
                            : '${e['name']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: p.onSurface)),
                    subtitle: Text(
                        'Net ${money(e['net'], currency: 'TRY')} · ${e['count']} ödeme',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: p.ink3)),
                    children: [_PayrollLines(m: e)],
                  ),
                ),
            ]),
    );
  }
}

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
                    style: TextStyle(
                        fontSize: 13,
                        color: bold ? p.onSurface : p.ink2,
                        fontWeight: bold ? FontWeight.w800 : null))),
            const SizedBox(width: 8),
            _rightFlex(
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(money(v, currency: 'TRY'),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                        color: p.onSurface)),
              ),
            ),
          ]),
        );
    return Column(children: [
      line('Brüt ücret', m['gross']),
      line('SGK + işsizlik (çalışan)', m['sgk_employee']),
      line('Gelir vergisi', m['income_tax']),
      line('Damga vergisi', m['stamp_tax']),
      if ((m['other_deduction'] as num? ?? 0) > 0)
        line('Diğer kesinti', m['other_deduction']),
      line('Net ödenen', m['net'], bold: true),
      line('SGK + işsizlik (işveren)', m['sgk_employer']),
      line('İşveren toplam maliyeti', m['employer_cost'], bold: true),
    ]);
  }
}

typedef _TaxRow = ({String period, String type, double balance});

/// Vergi/SGK: tum zamanlarin tahakkuk - odeme durumu; kalan satirda "Ode".
class _TaxCard extends StatelessWidget {
  const _TaxCard(
      {required this.taxes, required this.onPay, required this.onOpenDraft});
  final Map<String, dynamic> taxes;
  final void Function(_TaxRow) onPay;
  final void Function(String id) onOpenDraft;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    double n(dynamic v) => v is num ? v.toDouble() : 0;
    final lines = [
      for (final e in (taxes['lines'] as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
    return HanioSectionCard(
      key: const ValueKey('insight-taxes'),
      label: 'Vergi / SGK durumu',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            'Maaşlardan tahakkuk eden gelir vergisi, damga ve SGK (işçi + işveren) ile gider stopajı; "Vergi / SGK" ödemeleri düşülür. Dönem seçiminden bağımsızdır.',
            style: TextStyle(fontSize: 12, color: p.ink3)),
        const SizedBox(height: 8),
        if (lines.isEmpty)
          Text('Tahakkuk yok.', style: TextStyle(fontSize: 13.5, color: p.ink3))
        else
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${taxTypeLabels[l['tax_type']] ?? l['tax_type']} · ${periodText(l['period'])}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: p.onSurface)),
                        Text(
                            'Tahakkuk ${money(l['accrued'])} · ödenen ${money(l['paid'])}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: p.ink3)),
                      ]),
                ),
                const SizedBox(width: 8),
                _rightFlex(Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                            n(l['balance']) > 0.005
                                ? money(l['balance'], currency: 'TRY')
                                : n(l['balance']) < -0.005
                                    ? 'Fazla ${money(-n(l['balance']))}'
                                    : 'Ödendi',
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: n(l['balance']) > 0.005
                                    ? p.accentInk
                                    : p.primaryInk)),
                      ),
                      if (n(l['balance']) > 0.005)
                        TextButton(
                          key: ValueKey('pay-${l['tax_type']}-${l['period']}'),
                          style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              minimumSize: const Size(0, 30),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8)),
                          onPressed: () => l['draft_id'] != null
                              ? onOpenDraft('${l['draft_id']}')
                              : onPay((
                                  period: '${l['period']}',
                                  type: '${l['tax_type']}',
                                  balance: n(l['balance']),
                                )),
                          child: Text(l['draft_id'] != null ? 'Onayla' : 'Öde'),
                        ),
                    ])),
              ]),
            ),
      ]),
    );
  }
}

/// Otomatik KDV: aylik hesaplanan / indirilecek / devreden ve odeme durumu.
/// Kapanmis ayin kalani taslak odemedir; "Onayla" detayini acar.
class _VatCard extends StatelessWidget {
  const _VatCard(
      {required this.vat, required this.onOpen, required this.onSettings});
  final Map<String, dynamic> vat;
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
    return HanioSectionCard(
      key: const ValueKey('insight-vat'),
      label: 'KDV',
      action: TextButton(
          key: const ValueKey('vat-settings'),
          onPressed: onSettings,
          child: const Text('Ayarlar')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            'Onaylı satışların KDV\'sinden alış ve gider KDV\'si düşülür. Ay kapanınca ödenecek tutar taslak ödeme olarak eklenir; ödeyince onaylayın. Takip ${periodText(vat['from'])} ayından başlar.',
            style: TextStyle(fontSize: 12, color: p.ink3)),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 6, children: [
          _kv(context, 'Kalan', money(totals['remaining'], currency: 'TRY'),
              n(totals['remaining']) > 0.005 ? p.accentInk : p.primaryInk),
          _kv(context, 'Ödenen', money(totals['paid'], currency: 'TRY'),
              p.onSurface),
        ]),
        const SizedBox(height: 6),
        if (periods.isEmpty)
          Text('Henüz dönem yok.',
              style: TextStyle(fontSize: 13.5, color: p.ink3))
        else
          for (final v in periods) _period(context, v),
      ]),
    );
  }

  Widget _kv(BuildContext context, String k, String v, Color c) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(k, style: TextStyle(fontSize: 11.5, color: p.ink3)),
      Text(v,
          style:
              TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c)),
    ]);
  }

  Widget _period(BuildContext context, Map<String, dynamic> v) {
    final p = context.palette;
    double n(dynamic x) => x is num ? x.toDouble() : 0;
    final closed = v['closed'] == true;
    final payable = n(v['payable']);
    final remaining = payable - n(v['paid']);
    final draft = v['draft_id'];
    final String status;
    Color color = p.onSurface;
    if (!closed) {
      status = 'devam ediyor';
    } else if (draft != null && remaining > 0.005) {
      status = 'onay bekliyor';
      color = p.accentInk;
    } else if (payable > 0.005 && remaining <= 0.005) {
      status = 'ödendi';
      color = p.primaryInk;
    } else if (n(v['carry_out']) > 0.005) {
      status = 'devreden ${money(v['carry_out'])}';
    } else {
      status = 'ödenecek yok';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${periodText(v['period'])} · $status',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
            Text(
                'Hesaplanan ${money(v['output'])} · indirilecek ${money(v['input'])}${n(v['carry_in']) > 0.005 ? ' · devreden ${money(v['carry_in'])}' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ]),
        ),
        const SizedBox(width: 8),
        _rightFlex(
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(money(payable, currency: 'TRY'),
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: color)),
            ),
            if (closed && draft != null && remaining > 0.005)
              TextButton(
                key: ValueKey('vat-confirm-${v['period']}'),
                style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: () => onOpen('$draft'),
                child: const Text('Onayla'),
              ),
          ]),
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
      title: const Text('KDV takibi'),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<DateTime>(
            key: const ValueKey('vat-from'),
            initialValue: _from,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Başlangıç ayı',
                helperText: 'Önceki aylar hesaba katılmaz'),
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
            inputFormatters: [ThousandsInputFormatter()],
            decoration: const InputDecoration(
                labelText: 'Önceki aydan devreden KDV',
                suffixText: 'TRY',
                helperText: 'Beyannamedeki "sonraki döneme devreden KDV"'),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç')),
        FilledButton(
            key: const ValueKey('vat-settings-save'),
            onPressed: () => Navigator.pop(context, (
                  from: periodParam(_from),
                  carry: double.tryParse(unformatInput(_carryC.text)) ?? 0,
                )),
            child: const Text('Kaydet')),
      ],
    );
  }
}

/// Satir sonundaki tutar blogu: kalan alani alir ama saga yaslanir.
Widget _rightFlex(Widget child) =>
    Flexible(child: Align(alignment: Alignment.centerRight, child: child));

/// "Tahmin" rozeti: bu kartlardaki tutarlar kayit degildir, toplamlara girmez.
const _estimateChip =
    HanioChip('Tahmin', tone: HanioTone.amber, icon: Icons.auto_graph);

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
    String day(dynamic v) {
      final d = DateTime.tryParse('$v');
      return d == null
          ? ''
          : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    }

    return HanioSectionCard(
      key: const ValueKey('insight-estimate'),
      label: 'Tahmini kâr ve vergi · ${data['year'] ?? ''}',
      action: TextButton(
          key: const ValueKey('estimate-settings'),
          onPressed: onRate,
          child: Text('Oran %${numToInput(n(data['rate']))}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _estimateChip,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                'Satış (KDV hariç) ve diğer gelirlerden satılan malın maliyeti, hizmet alımları, giderler ve personel düşülür. Geçici vergi birikimli kârdan hesaplanır. Kesin tutar muhasebecinizin beyanıdır; hiçbir hesaba eklenmez.',
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 18, runSpacing: 6, children: [
          _kv(context, 'Yıllık kâr', money(totals['profit'], currency: 'TRY'),
              n(totals['profit']) < 0 ? p.danger : p.onSurface),
          _kv(context, 'Tahmini vergi', money(totals['tax'], currency: 'TRY'),
              p.accentInk),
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
                          '${q['label']}${q['closed'] == true ? '' : ' · devam ediyor'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.onSurface)),
                      Text(
                          'Gelir ${money(q['income'])} · gider ${money(q['cost'])} · kâr ${money(q['profit'])}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.ink3)),
                    ]),
              ),
              const SizedBox(width: 8),
              _rightFlex(
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(money(q['tax'], currency: 'TRY'),
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color:
                              n(q['tax']) > 0.005 ? p.accentInk : p.onSurface)),
                ),
                Text(
                    '${q['annual'] == true ? 'Yıllık beyan' : 'Son gün'} ${day(q['due_date'])}',
                    style: TextStyle(fontSize: 11, color: p.ink3)),
              ])),
            ]),
          ),
      ]),
    );
  }

  Widget _kv(BuildContext context, String k, String v, Color c) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(k, style: TextStyle(fontSize: 11.5, color: p.ink3)),
      Text(v,
          style:
              TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c)),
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
      label: 'Yaklaşan düzenli kayıtlar · 45 gün',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _estimateChip,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                'Son 6 ayda düzenli tekrarlanan ödemeler ve tahsilatlardan tahmin edildi. Kayıt değildir; kasaya ve toplamlara girmez. Gerçekleşince dokunup girebilirsiniz.',
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ),
        ]),
        const SizedBox(height: 6),
        for (final f in items.take(12))
          InkWell(
            key: ValueKey('forecast-${f.label}-${f.shortDate}'),
            onTap: () => onOpen(f),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                SizedBox(
                  width: 54,
                  child: Text(f.shortDate,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: p.ink2)),
                ),
                Icon(f.incoming ? Icons.south_west : Icons.north_east,
                    size: 16, color: f.incoming ? p.primaryInk : p.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(f.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: p.onSurface)),
                ),
                const SizedBox(width: 8),
                _rightFlex(FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                      '≈ ${f.incoming ? '' : '−'}${money(f.amount, currency: 'TRY')}',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                          color: p.ink2)),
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

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Tahmini vergi oranı'),
        content: TextField(
          key: const ValueKey('estimate-rate'),
          controller: _c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              suffixText: '%',
              helperText:
                  'Kurumlar vergisi %25. Şahıs şirketinde ortalama oranı girin.'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Vazgeç')),
          FilledButton(
              key: const ValueKey('estimate-rate-save'),
              onPressed: () => Navigator.pop(
                  context, double.tryParse(unformatInput(_c.text))),
              child: const Text('Kaydet')),
        ],
      );
}
