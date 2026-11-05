import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../partners/partners_module.dart';
import '../../../../payments/payments_module.dart';
import '../../../logic/kpi_format.dart';
import '../../../logic/kpi_layout.dart';
import 'kpi_card_parts.dart';
import 'kpi_def.dart';
import 'kpi_visuals.dart';

const _methodLabels = {
  'cash': 'Nakit',
  'credit_card': 'Kredi kartı',
  'eft': 'EFT / Havale',
  'check': 'Çek',
  'promissory_note': 'Senet',
};

const _accountTypes = {
  'cash': 'Kasa',
  'credit_card': 'Kredi kartı',
  'bank': 'Banka',
  'check_portfolio': 'Çek portföyü',
};

/// Tahsilat, alacak, kasa ve cek kartlari.
List<KpiDef> financeKpis() => [
      KpiDef(
        id: 'finance.collected',
        module: KpiModule.finance,
        title: 'Tahsilat',
        description: 'Dönemde alınan ödemelerin toplamı',
        icon: Icons.savings_outlined,
        sizes: const [KpiSize.s, KpiSize.w, KpiSize.l],
        onTap: (c) => c.goPayments(),
        builder: (c, s, d) =>
            kStatBody(c, s, d, fmt: moneyShort, color: c.palette.primary),
      ),
      KpiDef(
        id: 'finance.overdue',
        module: KpiModule.finance,
        title: 'Gecikmiş alacak',
        description: 'Vadesi geçmiş, tahsil edilmemiş taksitler',
        icon: Icons.error_outline,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goCollections(),
        builder: (c, s, d) => kBigBody(c,
            value: moneyShort(d.d('amount')),
            color: d.d('amount') > 0 ? c.palette.danger : null,
            caption: d.i('count') == 0
                ? 'Gecikmiş taksit yok'
                : '${d.i('count')} siparişte gecikme'),
      ),
      KpiDef(
        id: 'finance.upcoming',
        module: KpiModule.finance,
        title: 'Yaklaşan vadeler',
        description: 'Önümüzdeki 30 gün içinde vadesi gelecek taksitler',
        icon: Icons.event_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goPayments(),
        builder: (c, s, d) {
          final p = c.palette;
          final minis = kMiniRow([
            KpiMini(
                label: '7 gün içinde',
                value: moneyShort(d.d('total_7')),
                color: p.accentInk),
            KpiMini(label: '30 gün içinde', value: moneyShort(d.d('total_30'))),
          ]);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                minis,
                const SizedBox(height: 6),
                Expanded(
                  child: KpiFitList(empty: 'Yaklaşan vade yok', children: [
                    for (final e in d.items())
                      KpiListRow(
                        avatar: false,
                        title: '${e['customer_name'] ?? e['code'] ?? '—'}',
                        subtitle:
                            '${e['code'] ?? ''} · ${shortDate(e['due_date'])}',
                        trailing: moneyShort(kd(e['amount'])),
                      ),
                  ]),
                ),
              ]);
        },
      ),
      KpiDef(
        id: 'finance.aging',
        module: KpiModule.finance,
        title: 'Alacak yaşlandırma',
        description: 'Açık alacakların gecikme gününe göre dağılımı',
        icon: Icons.hourglass_bottom,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goPayments(),
        builder: (c, s, d) {
          final p = c.palette;
          final b = d.items('buckets');
          if (b.isEmpty) return const KpiEmpty();
          final mx = b
              .map((e) => kd(e['amount']))
              .fold<double>(0, (a, v) => v > a ? v : a);
          Color col(int i) =>
              i == 0 ? p.primary : Color.lerp(p.accent, p.danger, (i - 1) / 3)!;
          return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < b.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: LayoutBuilder(builder: (context, cs) {
                    final barMax = cs.maxHeight - 38;
                    final f = mx <= 0 ? 0.0 : kd(b[i]['amount']) / mx;
                    return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FittedBox(
                            child: Text(numShort(kd(b[i]['amount'])),
                                style: context.type.micro.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: p.onSurface)),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            height: (barMax * f)
                                .clamp(3, barMax < 3 ? 3 : barMax)
                                .toDouble(),
                            decoration: BoxDecoration(
                                color: col(i),
                                borderRadius: BorderRadius.circular(4)),
                          ),
                          const SizedBox(height: 3),
                          Text('${b[i]['label']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.micro
                                  .copyWith(fontWeight: FontWeight.w400)),
                        ]);
                  }),
                ),
              ),
          ]);
        },
      ),
      KpiDef(
        id: 'finance.accounts',
        module: KpiModule.finance,
        title: 'Kasa & banka',
        description: 'Aktif kasa ve banka hesaplarının güncel bakiyeleri',
        icon: Icons.account_balance_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goCashAccounts(),
        builder: (c, s, d) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          KpiMini(
              label: 'Toplam (TL karşılığı)',
              value: moneyShort(d.d('total_try')),
              color: c.palette.primary),
          const SizedBox(height: 4),
          Expanded(
            child: KpiFitList(empty: 'Hesap yok', rowHeight: 36, children: [
              for (final a in d.items())
                KpiListRow(
                  avatar: false,
                  title: '${a['name'] ?? ''}',
                  subtitle: _accountTypes['${a['type']}'] ?? '',
                  trailing:
                      moneyShortCur(kd(a['balance']), '${a['currency'] ?? ''}'),
                  trailingColor: kd(a['balance']) < 0 ? c.palette.danger : null,
                ),
            ]),
          ),
        ]),
      ),
      KpiDef(
        id: 'finance.checks',
        module: KpiModule.finance,
        title: 'Çek & senet portföyü',
        description:
            'Portföydeki çek/senetler ve 30 gün içinde vadesi gelenler',
        icon: Icons.receipt_outlined,
        snapshot: true,
        sizes: const [KpiSize.s, KpiSize.w],
        onTap: (c) => c.goChecks(),
        builder: (c, s, d) {
          if (s == KpiSize.s) {
            return kBigBody(c,
                value: moneyShort(d.d('amount')),
                caption:
                    '${d.i('count')} evrak · ${d.i('due_30_count')} tanesi 30 günde');
          }
          return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            kMiniRow([
              KpiMini(
                  label: 'Portföyde (${d.i('count')})',
                  value: moneyShort(d.d('amount'))),
              KpiMini(
                  label: '30 gün içinde (${d.i('due_30_count')})',
                  value: moneyShort(d.d('due_30_amount')),
                  color: c.palette.accentInk),
            ]),
            const SizedBox(height: 12),
            KpiTrackBar(
              fraction:
                  d.d('amount') <= 0 ? 0 : d.d('due_30_amount') / d.d('amount'),
              color: c.palette.accent,
              height: 9,
            ),
          ]);
        },
      ),
      KpiDef(
        id: 'finance.bounced',
        module: KpiModule.finance,
        title: 'Karşılıksız',
        description: 'Karşılıksız çıkan çek ve senetler',
        icon: Icons.report_gmailerrorred_outlined,
        snapshot: true,
        sizes: const [KpiSize.s],
        onTap: (c) => c.goChecks(status: PaymentRoutes.bouncedChecks),
        builder: (c, s, d) => kBigBody(c,
            value: moneyShort(d.d('amount')),
            color: d.i('count') > 0 ? c.palette.danger : null,
            caption: d.i('count') == 0
                ? 'Karşılıksız evrak yok'
                : '${d.i('count')} çek / senet'),
      ),
      KpiDef(
        id: 'finance.top_debtors',
        module: KpiModule.finance,
        title: 'En borçlu müşteriler',
        description: 'Cari bakiyesi en yüksek müşteriler',
        icon: Icons.person_search_outlined,
        snapshot: true,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goPartners(),
        builder: (c, s, d) => kRanked(s, d.items(),
            nameKey: 'name', valueKey: 'balance', fmt: moneyShort),
      ),
      KpiDef(
        id: 'finance.payment_methods',
        module: KpiModule.finance,
        title: 'Tahsilat yöntemleri',
        description: 'Dönemdeki tahsilatların ödeme yöntemine göre dağılımı',
        icon: Icons.credit_card_outlined,
        sizes: const [KpiSize.w, KpiSize.l],
        onTap: (c) => c.goPayments(),
        builder: (c, s, d) {
          final p = c.palette;
          final items = d.items();
          if (items.isEmpty) {
            return const KpiEmpty(text: 'Bu dönemde tahsilat yok');
          }
          final total = items.fold<double>(0, (a, e) => a + kd(e['amount']));
          return kDonutLegend(
              c,
              s,
              [
                for (var i = 0; i < items.length && i < 5; i++)
                  (
                    _methodLabels['${items[i]['method']}'] ??
                        '${items[i]['method']}',
                    kd(items[i]['amount']),
                    moneyShort(kd(items[i]['amount'])),
                    p.chartSeries[i % p.chartSeries.length],
                  ),
              ],
              center: kCenter(c, numShort(total), 'TL'));
        },
      ),
    ];
