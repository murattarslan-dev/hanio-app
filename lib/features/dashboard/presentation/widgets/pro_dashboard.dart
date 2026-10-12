import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../../core/utils/format.dart';
import '../../../orders/orders_module.dart';
import '../../../partners/partners_module.dart';
import '../../../payments/payments_module.dart';
import '../../../tasks/tasks_module.dart';
import '../../../warehouses/warehouses_module.dart';
import 'dash_charts.dart';

/// Dar ekranda (mobil) yazilari/bosluklari buyutmek icin.
bool _mob(BuildContext c) => !isWide(c);

const _brand = Color(0xFF0F766E);
const _brand50 = Color(0xFFE1F0EC);
const _green = Color(0xFF059669);
const _amber = Color(0xFFD97706);
const _red = Color(0xFFDC2626);
const _blue = Color(0xFF2563EB);
const _slate = Color(0xFF64748B);
const _cyan = Color(0xFF0891B2);
const _brandL = Color(0xFF57C79A);

double _d(dynamic v) => v is num ? v.toDouble() : 0;
int _i(dynamic v) => v is num ? v.toInt() : 0;
List<double> _dl(dynamic v) =>
    (v as List?)?.map((e) => e is num ? e.toDouble() : 0.0).toList() ?? const [];

const _shortMonths = ['', 'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];

/// Görev satırı alt yazısı: "Firma · Bugün 10:30" (veri varsa).
String _taskSubtitle(Map<String, dynamic> t) {
  var name = '';
  for (final k in const ['partner_name', 'customer_name', 'account_name', 'company', 'partner']) {
    final v = t[k];
    if (v != null && v.toString().trim().isNotEmpty) {
      name = v.toString().trim();
      break;
    }
  }
  // API UTC doner; yerel saate cevrilmezse Turkiye'de 3 saat geri gorunurdu.
  final due = DateTime.tryParse((t['due_date'] ?? '').toString())?.toLocal();
  var when = '';
  if (due != null) {
    final now = DateTime.now();
    final d0 = DateTime(now.year, now.month, now.day);
    final diff = DateTime(due.year, due.month, due.day).difference(d0).inDays;
    final day = switch (diff) {
      0 => 'Bugün',
      1 => 'Yarın',
      -1 => 'Dün',
      _ => '${due.day} ${_shortMonths[due.month]}',
    };
    final hasTime = due.hour != 0 || due.minute != 0;
    final time = hasTime ? ' ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}' : '';
    when = '$day$time';
  }
  if (name.isNotEmpty && when.isNotEmpty) return '$name · $when';
  return name.isNotEmpty ? name : when;
}

BoxDecoration _cardDeco(BuildContext c) => BoxDecoration(
      color: Theme.of(c).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(c).colorScheme.outlineVariant),
    );

Widget _cardHeader(BuildContext c, String title, {String? sub, Widget? trailing}) {
  final scheme = Theme.of(c).colorScheme;
  final mob = _mob(c);
  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: mob ? 15.5 : 13.5, fontWeight: FontWeight.w700)),
        if (sub != null) Text(sub, style: TextStyle(fontSize: mob ? 12.5 : 11.5, color: scheme.outline)),
      ]),
    ),
    if (trailing != null) trailing,
  ]);
}

Widget _legend(BuildContext c, Color color, String label, String value) {
  final fs = _mob(c) ? 13.5 : 12.5;
  return Padding(
    padding: EdgeInsets.symmetric(vertical: _mob(c) ? 5 : 3.5),
    child: Row(children: [
      Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 9),
      Text(label, style: TextStyle(fontSize: fs)),
      const Spacer(),
      Text(value, style: TextStyle(fontSize: fs, fontWeight: FontWeight.w700)),
    ]),
  );
}

Widget _tap(BuildContext c, String route, Widget child) => Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: BorderRadius.circular(16), onTap: () => c.go(route), child: child),
    );

// --------------------------------------------------------------- KPI strip

class DashKpis extends StatelessWidget {
  const DashKpis({super.key, required this.data});
  final Map data;

  (String, bool) _delta(List<double> s) {
    if (s.length < 2 || s[s.length - 2] == 0) return ('', true);
    final pct = ((s.last - s[s.length - 2]) / s[s.length - 2]) * 100;
    final up = pct >= 0;
    return ('${up ? '▲' : '▼'} %${pct.abs().toStringAsFixed(0)}', up);
  }

  @override
  Widget build(BuildContext context) {
    final col = (data['collections'] as Map?) ?? const {};
    final ord = (data['orders'] as Map?) ?? const {};
    final tsk = (data['tasks'] as Map?) ?? const {};
    final trend = (data['trend'] as Map?) ?? const {};
    final collectedS = _dl(trend['collected']);
    final revenueS = _dl(trend['revenue']);
    final dCol = _delta(collectedS);
    final dRev = _delta(revenueS);
    final tiles = [
      _kpi(context, 'Tahsil edilen', money(col['collected']), dCol.$1, dCol.$2, collectedS, _green,
          Icons.payments_outlined),
      _kpi(context, 'Ciro', money(ord['revenue']), dRev.$1, dRev.$2, revenueS, _brand,
          Icons.trending_up),
      _kpi(context, 'Vadesi geçen', money(col['overdue']), 'tahsilat', false, collectedS, _red,
          Icons.error_outline),
      _kpi(context, 'Bekleyen görev', '${_i(tsk['todo']) + _i(tsk['in_progress'])}',
          '${_i(tsk['done'])} tamam', true, revenueS, const Color(0xFFDB2777), Icons.checklist_outlined),
    ];
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 620 ? 4 : 2;
      const sp = 12.0;
      final w = (c.maxWidth - sp * (cols - 1)) / cols;
      return Wrap(spacing: sp, runSpacing: sp, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
    });
  }

  Widget _kpi(BuildContext c, String label, String value, String delta, bool up, List<double> spark,
      Color color, IconData icon) {
    final scheme = Theme.of(c).colorScheme;
    final mob = _mob(c);
    return Container(
      decoration: _cardDeco(c),
      padding: EdgeInsets.fromLTRB(mob ? 16 : 15, mob ? 16 : 14, mob ? 16 : 15, mob ? 14 : 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: mob ? 13 : 12, color: scheme.outline, fontWeight: FontWeight.w600))),
          Icon(icon, size: mob ? 17 : 15, color: color),
        ]),
        SizedBox(height: mob ? 10 : 8),
        Text(value, style: TextStyle(fontSize: mob ? 26 : 22, fontWeight: FontWeight.w800, letterSpacing: -.4)),
        const SizedBox(height: 2),
        Text(delta,
            style: TextStyle(fontSize: mob ? 12.5 : 11.5, fontWeight: FontWeight.w700, color: delta.startsWith('▼') || !up ? _red : _green)),
        SizedBox(height: mob ? 10 : 8),
        Sparkline(points: spark, color: color, height: mob ? 30 : 26),
      ]),
    );
  }
}

// --------------------------------------------------------------- Today tasks

class DashTodayTasks extends StatelessWidget {
  const DashTodayTasks({super.key, required this.tasks});
  final List tasks;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = tasks.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return _tap(
      context,
      TaskRoutes.list,
      Container(
        decoration: _cardDeco(context),
        padding: EdgeInsets.all(_mob(context) ? 18 : 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(context, 'Bugün yapılacaklar',
              sub: items.isEmpty ? 'Bugün için iş yok' : '${items.length} iş',
              trailing: const Text('Görevler →',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _brand))),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Bugün vadesi gelen görev yok. 🎉', style: TextStyle(color: scheme.outline)),
            )
          else
            LayoutBuilder(builder: (context, c) {
              final two = c.maxWidth >= 620;
              final rows = [for (final t in items) _row(context, t)];
              if (!two) return Column(children: rows);
              // iki sutun
              final half = (rows.length / 2).ceil();
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Column(children: rows.sublist(0, half))),
                const SizedBox(width: 22),
                Expanded(child: Column(children: rows.sublist(half))),
              ]);
            }),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> t) {
    final scheme = Theme.of(context).colorScheme;
    final mob = _mob(context);
    final pr = (t['priority'] ?? 'normal').toString();
    final (plabel, pcolor) = switch (pr) {
      'high' => ('Yüksek', _red),
      'low' => ('Düşük', _slate),
      _ => ('Orta', _brand),
    };
    final sub = _taskSubtitle(t);
    return Container(
      padding: EdgeInsets.symmetric(vertical: mob ? 11 : 9),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
      child: Row(children: [
        Container(width: 20, height: 20, decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.45), width: 2),
        )),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((t['title'] ?? '').toString(),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: mob ? 14.5 : 13.5, fontWeight: FontWeight.w600)),
            if (sub.isNotEmpty)
              Text(sub,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: mob ? 12 : 11, color: scheme.outline)),
          ]),
        ),
        const SizedBox(width: 8),
        _pill(plabel, pcolor),
      ]),
    );
  }
}

Widget _pill(String text, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
    );

// --------------------------------------------------------------- Charts

class DashCharts extends StatelessWidget {
  const DashCharts({super.key, required this.data});
  final Map data;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final trend = SizedBox(height: 250, child: _trendCard(context));
      final donut = SizedBox(height: 224, child: _donutCard(context));
      final stok = SizedBox(height: 216, child: _stokCard(context));
      final orders = SizedBox(height: 224, child: _ordersCard(context));
      final ring = SizedBox(height: 224, child: _ringCard(context));
      if (w >= 900) {
        return Column(children: [
          SizedBox(
            height: 232,
            child: Row(children: [
              Expanded(flex: 2, child: _trendCard(context)),
              const SizedBox(width: 14),
              Expanded(child: _donutCard(context)),
            ]),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 210,
            child: Row(children: [
              Expanded(child: _stokCard(context)),
              const SizedBox(width: 14),
              Expanded(child: _ordersCard(context)),
              const SizedBox(width: 14),
              Expanded(child: _ringCard(context)),
            ]),
          ),
        ]);
      } else if (w >= 600) {
        return Column(children: [
          trend,
          const SizedBox(height: 14),
          SizedBox(height: 210, child: Row(children: [Expanded(child: _donutCard(context)), const SizedBox(width: 14), Expanded(child: _stokCard(context))])),
          const SizedBox(height: 14),
          SizedBox(height: 210, child: Row(children: [Expanded(child: _ordersCard(context)), const SizedBox(width: 14), Expanded(child: _ringCard(context))])),
        ]);
      }
      return Column(children: [
        trend, const SizedBox(height: 12),
        donut, const SizedBox(height: 12),
        stok, const SizedBox(height: 12),
        orders, const SizedBox(height: 12),
        ring,
      ]);
    });
  }

  Widget _shell(BuildContext c, String route, Widget child) =>
      _tap(c, route, Container(decoration: _cardDeco(c), padding: EdgeInsets.all(_mob(c) ? 18 : 16), child: child));

  Widget _trendCard(BuildContext c) {
    final t = (data['trend'] as Map?) ?? const {};
    return _shell(c, PaymentRoutes.list, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _cardHeader(c, 'Tahsilat & Ciro trendi',
          sub: 'Son 6 ay',
          trailing: const Row(children: [
            Text('● Ciro', style: TextStyle(fontSize: 11.5, color: _brand, fontWeight: FontWeight.w600)),
            SizedBox(width: 12),
            Text('● Tahsilat', style: TextStyle(fontSize: 11.5, color: _amber, fontWeight: FontWeight.w600)),
          ])),
      const SizedBox(height: 12),
      Expanded(
        child: TrendChart(
          months: ((t['months'] as List?) ?? const []).map((e) => e.toString()).toList(),
          revenue: _dl(t['revenue']),
          collected: _dl(t['collected']),
          line: _brand,
          accent: _amber,
        ),
      ),
    ]));
  }

  Widget _donutCard(BuildContext c) {
    final p = (data['partners'] as Map?) ?? const {};
    final cust = _i(p['customers']), sup = _i(p['suppliers']), lead = _i(p['leads']);
    final total = cust + sup + lead;
    return _shell(c, PartnerRoutes.list, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _cardHeader(c, 'Partner dağılımı', sub: 'Toplam $total kayıt'),
      const SizedBox(height: 8),
      Expanded(
        child: Row(children: [
          DonutChart(
            size: 118,
            segments: [(cust.toDouble(), _brand), (sup.toDouble(), _blue), (lead.toDouble(), _amber)],
            center: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$total', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              Text('toplam', style: TextStyle(fontSize: 10.5, color: Theme.of(c).colorScheme.outline)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              _legend(c, _brand, 'Müşteri', '$cust'),
              _legend(c, _blue, 'Tedarikçi', '$sup'),
              _legend(c, _amber, 'Aday', '$lead'),
            ]),
          ),
        ]),
      ),
    ]));
  }

  Widget _stokCard(BuildContext c) {
    final s = (data['stock'] as Map?) ?? const {};
    final top = ((s['top'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final maxQ = top.isEmpty ? 1.0 : top.map((e) => _d(e['quantity'])).reduce((a, b) => a > b ? a : b);
    const barColors = [_cyan, _brand, _brandL];
    return _shell(c, WarehouseRoutes.list, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _cardHeader(c, 'Stok — en çok 3 ürün',
          sub: '${qty(s['total_quantity'])} adet · ${_i(s['product_count'])} kalem'),
      const SizedBox(height: 12),
      Expanded(
        child: top.isEmpty
            ? Center(child: Text('Veri yok', style: TextStyle(color: Theme.of(c).colorScheme.outline)))
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < top.length; i++) ...[
                  _bar(c, (top[i]['name'] ?? '').toString(), _d(top[i]['quantity']), maxQ,
                      barColors[i % barColors.length]),
                  if (i < top.length - 1) const SizedBox(height: 12),
                ],
              ]),
      ),
    ]));
  }

  Widget _bar(BuildContext c, String name, double val, double max, Color color) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
        Text(qty(val), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: max <= 0 ? 0 : (val / max),
          minHeight: 9,
          backgroundColor: _brand50,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      ),
    ]);
  }

  Widget _ordersCard(BuildContext c) {
    final o = (data['orders'] as Map?) ?? const {};
    final paid = _i(o['paid']), part = _i(o['partial']), unpaid = _i(o['unpaid']);
    return _shell(c, '/home/m/orders', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _cardHeader(c, 'Siparişler',
          sub: 'Ödeme durumu',
          trailing: Text(money(o['revenue']), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Row(children: [
          if (paid > 0) Expanded(flex: paid, child: Container(height: 12, color: _green)),
          if (part > 0) Expanded(flex: part, child: Container(height: 12, color: _amber)),
          if (unpaid > 0) Expanded(flex: unpaid, child: Container(height: 12, color: _red)),
          if (paid + part + unpaid == 0) Expanded(child: Container(height: 12, color: _brand50)),
        ]),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          _legend(c, _green, 'Ödendi', '$paid'),
          _legend(c, _amber, 'Kısmi', '$part'),
          _legend(c, _red, 'Ödenmedi', '$unpaid'),
        ]),
      ),
    ]));
  }

  Widget _ringCard(BuildContext c) {
    final t = (data['tasks'] as Map?) ?? const {};
    final todo = _i(t['todo']), prog = _i(t['in_progress']), done = _i(t['done']);
    final total = todo + prog + done;
    final f = total == 0 ? 0.0 : done / total;
    return _shell(c, '/home/m/tasks', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _cardHeader(c, 'Görev tamamlanma', sub: 'Toplam $total görev'),
      const SizedBox(height: 8),
      Expanded(
        child: Row(children: [
          RingChart(
            size: 104,
            fraction: f,
            color: const Color(0xFFDB2777),
            center: Text('%${(f * 100).round()}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              _legend(c, _green, 'Tamam', '$done'),
              _legend(c, _blue, 'Devam', '$prog'),
              _legend(c, _slate, 'Yapılacak', '$todo'),
            ]),
          ),
        ]),
      ),
    ]));
  }
}

// --------------------------------------------------------------- Recent orders

class DashRecentOrders extends StatelessWidget {
  const DashRecentOrders({super.key, required this.orders});
  final List orders;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = orders.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return _tap(
      context,
      OrderRoutes.list,
      Container(
        decoration: _cardDeco(context),
        padding: EdgeInsets.all(_mob(context) ? 18 : 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(context, 'Son siparişler',
              sub: 'En güncel ${items.length} kayıt',
              trailing: const Text('Tümünü gör →',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _brand))),
          const SizedBox(height: 6),
          if (items.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('Sipariş yok', style: TextStyle(color: scheme.outline)))
          else
            for (final o in items) _row(context, o),
        ]),
      ),
    );
  }

  Widget _row(BuildContext c, Map<String, dynamic> o) {
    final scheme = Theme.of(c).colorScheme;
    final name = (o['customer_name'] ?? o['code'] ?? 'Sipariş').toString();
    final ps = (o['payment_status'] ?? '').toString();
    final (plabel, pcolor) = switch (ps) {
      'paid' => ('Ödendi', _green),
      'partial' => ('Kısmi', _amber),
      _ => ('Ödenmedi', _red),
    };
    final initials = name.trim().isEmpty
        ? '?'
        : name.trim().split(RegExp(r'\s+')).take(2).map((e) => e[0]).join().toUpperCase();
    const avatarColors = [_brand, _blue, _amber, Color(0xFF7C3AED), _cyan];
    final ac = avatarColors[name.hashCode.abs() % avatarColors.length];
    final mob = _mob(c);
    return Container(
      padding: EdgeInsets.symmetric(vertical: mob ? 12 : 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
      child: Row(children: [
        CircleAvatar(radius: mob ? 16 : 14, backgroundColor: ac, child: Text(initials, style: TextStyle(color: Colors.white, fontSize: mob ? 12 : 11, fontWeight: FontWeight.w700))),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: mob ? 14.5 : 13.5, fontWeight: FontWeight.w600)),
            Text('${o['code'] ?? ''} · ${(o['order_date'] ?? '').toString().split('T').first}',
                style: TextStyle(fontSize: mob ? 12 : 11, color: scheme.outline)),
          ]),
        ),
        const SizedBox(width: 8),
        _pill(plabel, pcolor),
        const SizedBox(width: 12),
        Text(money(o['grand_total'], currency: (o['currency'] ?? '').toString()),
            style: TextStyle(fontSize: mob ? 14 : 13, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
