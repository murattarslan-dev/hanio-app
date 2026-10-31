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
      if (!mounted) return;
      setState(() {
        _data = d;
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
      double? amount}) async {
    final ok = await context.pushNewPayment(
        direction: direction,
        kind: kind,
        taxType: taxType,
        period: period,
        amount: amount);
    if (ok == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RouteReloadListener(
        onReappear: (_) => _load(),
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
      ),
      if (n(ex['withholding']) > 0.005)
        _note(
            'Bu dönemde ödenen stopaj: ${money(ex['withholding'], currency: 'TRY')} (gelir vergisi tahakkuku; muhtasarla ödenir).'),
      if (payroll != null) _PayrollCard(payroll: payroll),
      if (taxes != null)
        _TaxCard(
          taxes: taxes,
          onPay: (l) => _newPayment(
              direction: 'out',
              kind: 'tax',
              taxType: l.type,
              period: l.period,
              amount: l.balance),
        ),
    ];
  }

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
    final max = lines.fold<double>(0, (m, l) => l.amount > m ? l.amount : m);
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
                          Flexible(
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
                        ]),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: max > 0 ? l.amount / max : 0,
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
            Flexible(
              child: FittedBox(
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
  const _TaxCard({required this.taxes, required this.onPay});
  final Map<String, dynamic> taxes;
  final void Function(_TaxRow) onPay;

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
                Flexible(
                    child: Column(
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
                          onPressed: () => onPay((
                            period: '${l['period']}',
                            type: '${l['tax_type']}',
                            balance: n(l['balance']),
                          )),
                          child: const Text('Öde'),
                        ),
                    ])),
              ]),
            ),
      ]),
    );
  }
}
