import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/contact_links.dart';
import '../../../core/utils/external_url.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/expense_math.dart';
import '../logic/payment_detail_cubit.dart';
import '../logic/payment_rules.dart';
import '../payments_module.dart';
import 'checks_page.dart' show CheckListTile;
import 'payments_list_page.dart' show paymentMethodLabels;
import 'widgets/check_attachments.dart';
import 'widgets/info_tip.dart';
import 'widgets/payment_cancel_dialog.dart';
import 'widgets/payment_confirm_dialog.dart';
import '../../../core/shell/shell_actions.dart';

class PaymentDetailPage extends StatelessWidget {
  const PaymentDetailPage({super.key, required this.id, this.repository});
  final String id;

  /// Verilmezse API'ye giden [PaymentRepository] (testte mock).
  final PaymentRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentDetailCubit(repository ?? PaymentRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<PaymentDetailCubit>().load(),
        child: _DetailView(id: id),
      ),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PaymentDetailCubit, PaymentDetailState>(
      builder: (context, state) {
        final p = context.palette;
        final cubit = context.read<PaymentDetailCubit>();
        final wide = isWide(context);
        final body = switch (state.status) {
          PaymentDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          // Hata: "Tekrar dene"; mobilde asagi cekerek de yenilenir.
          PaymentDetailStatus.error => wide
              ? HanioError(message: state.error, onRetry: cubit.load)
              : RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 80, 16, 116),
                    children: [
                      HanioError(message: state.error, onRetry: cubit.load)
                    ],
                  ),
                ),
          PaymentDetailStatus.loaded => _content(context, state),
        };
        final loaded = state.status == PaymentDetailStatus.loaded;
        // Baslik kayda ozgu: kod (THS-0012 / ODM-0003), taslakta "Taslak Ödeme".
        final title = !loaded
            ? null
            : isDraft(state.payment)
                ? 'Taslak Ödeme'
                : paymentTitle(state.payment);
        if (isWide(context)) {
          // Kabuk disinda da (test/onizleme) dugmeler Material bulsun.
          return Material(
              type: MaterialType.transparency,
              child: Column(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                      color: p.surface,
                      border: Border(bottom: BorderSide(color: p.line))),
                  child: Row(children: [
                    IconButton(
                        tooltip: 'Geri',
                        icon: Icon(Icons.arrow_back, color: p.onSurface),
                        // Geldigi sayfaya (siparis, partner, kasa) don.
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.goPayments()),
                    const SizedBox(width: 6),
                    Text(title ?? 'Tahsilat',
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: p.onSurface)),
                  ]),
                ),
                Expanded(child: body),
              ]));
        }
        // Mobil kabuk basligi: kayit kodu, taslak "Taslak Ödeme".
        return ShellTitle(
          title: title,
          child: Scaffold(body: body),
        );
      },
    );
  }

  Widget _content(BuildContext context, PaymentDetailState state) {
    final wide = isWide(context);
    final p = context.palette;
    final pay = state.payment;
    final cur = (pay['currency'] ?? '').toString();
    final out = (pay['direction'] ?? '') == 'out';
    // Palet yeşil token'ı içermez: giriş/tahsilat için marka teal'i kullanılır.
    final dirColor = out ? p.danger : p.primary;
    final dirTint = out ? p.dangerBg : p.primaryTint;
    final dirInk = out ? p.danger : p.primaryInk;
    final fx = (pay['fx_rate_to_try'] is num)
        ? (pay['fx_rate_to_try'] as num).toDouble()
        : 1.0;
    final amount =
        (pay['amount'] is num) ? (pay['amount'] as num).toDouble() : 0.0;
    final allocs = (pay['allocations'] as List?) ?? const [];
    final method = paymentMethodLabels[(pay['method'] ?? '').toString()] ??
        (pay['method'] ?? '').toString();
    final status = (pay['status'] ?? '').toString();
    final voided = isVoided(pay);
    final cubit = context.read<PaymentDetailCubit>();

    // Bakiye/tutar özet kartı (kasa detay tasarımının merkez bloğu).
    final summaryCard = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
                color: dirTint, borderRadius: BorderRadius.circular(16)),
            child: Icon(out ? Icons.arrow_upward : Icons.arrow_downward,
                color: dirInk, size: 26),
          ),
          const SizedBox(height: 12),
          Text(
            paymentTitle(pay),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: p.onSurface),
          ),
          const SizedBox(height: 4),
          Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                    expenseKindLabels[pay['expense_kind']] ??
                        (out ? 'Ödeme (çıkış)' : 'Tahsilat (giriş)'),
                    style: TextStyle(fontSize: 12.5, color: p.ink3)),
                HanioChip(paymentStatusLabels[status] ?? status,
                    tone: switch (status) {
                      'cleared' => HanioTone.teal,
                      'draft' => HanioTone.amber,
                      'cancelled' || 'bounced' => HanioTone.danger,
                      _ => HanioTone.neutral,
                    }),
              ]),
          const SizedBox(height: 16),
          Text('Tutar',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: p.ink3)),
          const SizedBox(height: 2),
          // Buyuk tutar tek satirda kalir, sigmazsa kuculur.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              money(pay['amount'], currency: cur),
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: voided ? p.ink3 : dirColor,
                  decoration: voided ? TextDecoration.lineThrough : null),
            ),
          ),
          if (cur != 'TRY' && fx > 0) ...[
            const SizedBox(height: 6),
            Text(
                'TRY karşılığı: ${money(amount * fx, currency: 'TRY')}  (kur $fx)',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ],
          // Taslak henuz odenmedi: yontem onayda secilir, gosterilmez.
          if (!isDraft(pay)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(999)),
              child: Text(method,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.ink2)),
            ),
          ],
        ],
      ),
    );

    final infoCard = _sectionCard(
      context,
      'Bilgiler',
      _infoRows(context, [
        (out ? 'Tedarikçi' : 'Müşteri', pay['customer_name']),
        ('Kategori', pay['category']),
        if (!isDraft(pay)) ('Kasa/Hesap', pay['account_name']),
        ('Kaydeden', pay['user_name']),
        // Taslakta tarih odeme son gunudur.
        (
          isDraft(pay) ? 'Son ödeme günü' : 'Tarih',
          dayText(pay['received_at'])
        ),
        ('Referans', pay['reference_no']),
        if (pay['card_installments'] != null) ('Kart', cardTermsText(pay)),
        ('Not', pay['note']),
      ]),
    );

    final expenseCard = _expenseCard(context, pay, cur);

    // Fatura / belge: foto (kamera/galeri) ya da PDF; ozel klasor (invoices).
    final files = [
      for (final f in (pay['attachments'] as List?) ?? const [])
        if (f is Map) Map<String, dynamic>.from(f),
    ];
    final filesCard =
        _sectionCard(context, 'Fatura / belgeler (${files.length})', [
      const SizedBox(height: 6),
      if (voided && files.isEmpty)
        Text('Belge yok.', style: TextStyle(fontSize: 13.5, color: p.ink3))
      else
        CheckAttachmentsField(
          key: const ValueKey('payment-files'),
          files: files,
          // Iptal edilen kayda belge eklenmez / silinmez.
          readOnly: voided,
          upload: cubit.repository.uploadInvoice,
          onAdded: (f) async {
            final err = await cubit.addAttachment(f);
            if (err != null && context.mounted) _snack(context, err);
          },
          onRemove: (f) async {
            final name = (f['file_name'] ?? '').toString();
            if (!await confirmAction(context,
                title: 'Belge silinsin mi?',
                message:
                    '${name.isEmpty ? 'Bu belge' : name} kayıttan kaldırılır. Bu işlem geri alınamaz.',
                confirmLabel: 'Sil')) {
              return;
            }
            final err = await cubit.removeAttachment('${f['id']}');
            if (err != null && context.mounted) _snack(context, err);
          },
        ),
    ]);

    final canRelease = status == 'cleared' && pay['source'] == null;
    final allocCard = _sectionCard(
      context,
      'Siparişe dağıtım (${allocs.length})',
      allocs.isEmpty
          ? [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Bir taksite dağıtılmadı.',
                    style: TextStyle(fontSize: 13.5, color: p.ink3)),
              ),
            ]
          : [
              for (int i = 0; i < allocs.length; i++)
                _allocRow(context, Map<String, dynamic>.from(allocs[i] as Map),
                    cur: cur,
                    showDivider: i < allocs.length - 1,
                    onRelease: canRelease && !state.busy
                        ? () => _release(context,
                            Map<String, dynamic>.from(allocs[i] as Map))
                        : null),
            ],
    );

    final unalloc = hasUnallocated(pay);
    final unallocCard = !unalloc
        ? null
        : Container(
            key: const ValueKey('unallocated-card'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: p.accentBg, borderRadius: BorderRadius.circular(16)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(
                      'Açıkta kalan: ${money(pay['unallocated_amount'], currency: cur)}',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.accentInk)),
                ),
                InfoTip(PaymentTerms.unallocated, color: p.accentInk),
              ]),
              const SizedBox(height: 4),
              Text(
                  'Bu tutar henüz bir siparişe bağlanmadı (avans). Yeni sipariş onaylanınca da otomatik bağlanır.',
                  style: TextStyle(fontSize: 12.5, color: p.accentInk)),
              if (pay['can_allocate'] == true) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                    onPressed: state.busy
                        ? null
                        : () => _done(context, cubit.allocateAuto(),
                            'Taksitlere bağlandı'),
                    icon: const Icon(Icons.link, size: 18),
                    label: const Text('Taksitlere bağla (en eski vade)')),
              ],
            ]),
          );

    final cancelledBox = status != 'cancelled'
        ? null
        : Container(
            key: const ValueKey('cancelled-box'),
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: p.dangerBg, borderRadius: BorderRadius.circular(14)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Bu kayıt iptal edildi',
                  style:
                      TextStyle(fontWeight: FontWeight.w800, color: p.danger)),
              const SizedBox(height: 4),
              Text(
                  [
                    if ((pay['cancelled_at'] ?? '').toString().isNotEmpty)
                      dayText(pay['cancelled_at']),
                    if ((pay['cancelled_by_name'] ?? '').toString().isNotEmpty)
                      pay['cancelled_by_name'],
                  ].join(' · '),
                  style: TextStyle(fontSize: 12.5, color: p.danger)),
              if ((pay['cancel_reason'] ?? '').toString().isNotEmpty)
                Text('Neden: ${pay['cancel_reason']}',
                    style: TextStyle(fontSize: 12.5, color: p.danger)),
              const SizedBox(height: 4),
              Text('Kasa, cari ve taksit etkisi ters kayıtla geri alındı.',
                  style: TextStyle(fontSize: 12, color: p.ink3)),
            ]),
          );

    final block = (pay['cancel_block'] ?? '').toString();
    final draft = isDraft(pay);
    // Taslak (otomatik KDV): kasaya islemedi; odeyince onaylanir.
    final dueIn = draftDaysLeft(pay['received_at'], DateTime.now());
    final overdue = dueIn != null && dueIn < 0;
    final boxInk = overdue ? p.danger : p.accentInk;
    final draftBox = !draft
        ? null
        : Container(
            key: const ValueKey('draft-box'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: overdue ? p.dangerBg : p.accentBg,
                borderRadius: BorderRadius.circular(16),
                border: overdue ? Border.all(color: p.danger) : null),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  'Son ödeme günü: ${dayText(pay['received_at'])}${draftDueText(dueIn)}',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: boxInk)),
              const SizedBox(height: 4),
              Text(
                  'Bu tutar onaylı satış ve alışlarınızdan otomatik hesaplandı; dönemde değişiklik olursa güncellenir. Kasadan henüz düşülmedi. Ödemeyi yaptığınızda onaylayın.',
                  style: TextStyle(fontSize: 12.5, color: boxInk)),
              const SizedBox(height: 10),
              FilledButton.icon(
                  key: const ValueKey('confirm-draft'),
                  onPressed: state.busy ? null : () => _confirm(context, pay),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Ödemeyi onayla')),
            ]),
          );
    final actions = Wrap(spacing: 8, runSpacing: 8, children: [
      if (!draft) ...[
        OutlinedButton.icon(
            onPressed: () => _receipt(context),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: const Text('Makbuz')),
        OutlinedButton.icon(
            onPressed: () => openWhatsAppChat('', receiptShareText(pay)),
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: const Text("WhatsApp'la gönder")),
      ],
      if (pay['can_cancel'] == true)
        OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: p.danger, side: BorderSide(color: p.danger)),
            onPressed: state.busy ? null : () => _cancel(context, pay),
            icon: const Icon(Icons.block, size: 18),
            label: const Text('İptal et')),
    ]);

    // Bu odemeyle alinan ya da tedarikciye verilen cek/senetler.
    final notes = [
      for (final c in (pay['checks'] as List?) ?? const [])
        if (c is Map) {...Map<String, dynamic>.from(c), 'currency': cur},
    ];
    final notesCard = notes.isEmpty
        ? null
        : _sectionCard(context,
            out ? 'Verilen çek/senet (${notes.length})' : 'Alınan çek/senet', [
            for (final c in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CheckListTile(
                    check: c, onTap: () => context.goCheckDetail('${c['id']}')),
              ),
          ]);

    final List<Widget> children = [
      summaryCard,
      const SizedBox(height: 12),
      if (draftBox != null) ...[draftBox, const SizedBox(height: 12)],
      if (!draft) Align(alignment: Alignment.centerLeft, child: actions),
      if (pay['can_cancel'] != true && block.isNotEmpty && !voided && !draft)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Icon(Icons.info_outline, size: 15, color: p.ink3),
            const SizedBox(width: 6),
            Expanded(
                child: Text('İptal edilemez: $block',
                    style: TextStyle(fontSize: 12, color: p.ink3))),
          ]),
        ),
      const SizedBox(height: 12),
      if (cancelledBox != null) ...[cancelledBox, const SizedBox(height: 12)],
      if (unallocCard != null) ...[unallocCard, const SizedBox(height: 12)],
      if (notesCard != null) ...[notesCard, const SizedBox(height: 12)],
      if (expenseCard != null) ...[expenseCard, const SizedBox(height: 12)],
      filesCard,
      const SizedBox(height: 12),
    ];
    // Yan yana yalniz icerik alani yeterince genisse (sidebar dahil
    // pencere genisligi degil); dar alanda kartlar alt alta.
    // Carisiz kayitta (gider, maas, vergi) siparis dagitimi olmaz: kart yok.
    final showAllocs = pay['customer_id'] != null || allocs.isNotEmpty;
    if (!showAllocs) {
      children.add(infoCard);
    } else {
      children.add(LayoutBuilder(
        builder: (context, c) => c.maxWidth >= 760
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: infoCard),
                const SizedBox(width: 12),
                Expanded(child: allocCard),
              ])
            : Column(
                children: [infoCard, const SizedBox(height: 12), allocCard]),
      ));
    }

    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 116),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(children: children),
          ),
        ),
      ],
    );
    // Mobilde asagi cekip yenileme (veri korunur, spinner'a donmez).
    return wide ? list : RefreshIndicator(onRefresh: cubit.load, child: list);
  }

  /// Gider / maas / vergi kalemleri (API'nin kaydettigi degerler).
  Widget? _expenseCard(
      BuildContext context, Map<String, dynamic> pay, String cur) {
    double n(String k) => (pay[k] as num?)?.toDouble() ?? 0;
    String m(double v) => money(v, currency: cur);
    final per = periodText(pay['period']);
    switch (pay['expense_kind']) {
      case 'expense':
        final vat = n('vat_amount');
        final wh = n('withholding_amount');
        return _sectionCard(context, 'Gider', [
          ..._infoRows(context, [
            ('KDV hariç', m(n('amount') - vat + wh)),
            (
              'KDV (%${(n('vat_rate')).toStringAsFixed(n('vat_rate') % 1 == 0 ? 0 : 2)})',
              m(vat)
            ),
            if (wh > 0) ('Stopaj', '${m(wh)} (vergi borcu olarak kaydedildi)'),
            ('Ödenen', m(n('amount'))),
          ]),
        ]);
      case 'payroll':
        final cost = employerCost(
            gross: n('gross_salary'),
            sgkEmployer: n('sgk_employer'),
            unemploymentEmployer: n('unemployment_employer'));
        return _sectionCard(context, 'Bordro', [
          ..._infoRows(context, [
            ('Personel', pay['employee_name']),
            ('Dönem', per),
            ('Brüt ücret', m(n('gross_salary'))),
            ('SGK (işçi)', m(n('sgk_employee'))),
            ('İşsizlik (işçi)', m(n('unemployment_employee'))),
            ('Gelir vergisi', m(n('income_tax'))),
            ('Damga vergisi', m(n('stamp_tax'))),
            if (n('other_deduction') > 0)
              ('Diğer kesinti', m(n('other_deduction'))),
            ('Net ödenen', m(n('amount'))),
            ('SGK (işveren)', m(n('sgk_employer'))),
            ('İşsizlik (işveren)', m(n('unemployment_employer'))),
            ('İşveren maliyeti', m(cost)),
          ]),
        ]);
      case 'tax':
        return _sectionCard(context, 'Vergi / SGK ödemesi', [
          ..._infoRows(context, [
            ('Tür', taxTypeLabels[pay['tax_type']] ?? pay['tax_type']),
            ('Dönem', per),
          ]),
        ]);
    }
    return null;
  }

  Widget _sectionCard(BuildContext context, String title, List<Widget> rows) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            trUpper(title),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: p.ink3,
            ),
          ),
          const SizedBox(height: 6),
          ...rows,
        ],
      ),
    );
  }

  List<Widget> _infoRows(BuildContext context, List<(String, dynamic)> rows) {
    final p = context.palette;
    final visible =
        rows.where((r) => (r.$2 ?? '').toString().isNotEmpty).toList();
    if (visible.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('Bilgi yok.',
              style: TextStyle(fontSize: 13.5, color: p.ink3)),
        ),
      ];
    }
    return [
      for (int i = 0; i < visible.length; i++)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: i < visible.length - 1
              ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                child: Text(visible[i].$1,
                    style: TextStyle(
                        fontSize: 12,
                        color: p.ink3,
                        fontWeight: FontWeight.w600)),
              ),
              Expanded(
                child: Text(
                  visible[i].$2.toString(),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.onSurface),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _allocRow(BuildContext context, Map<String, dynamic> a,
      {required String cur,
      required bool showDivider,
      VoidCallback? onRelease}) {
    final p = context.palette;
    final ocur = (a['order_currency'] ?? cur).toString();
    final due = dayText(a['due_date']);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: showDivider
          ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
          : null,
      child: LayoutBuilder(
          builder: (context, c) => Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                        color: p.primaryTint,
                        borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.receipt_long_outlined,
                        size: 16, color: p.primaryInk),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              '${a['order_code'] ?? 'Sipariş'} · ${a['seq'] ?? ''}. taksit',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: p.onSurface)),
                          Text(
                              [
                                if (due.isNotEmpty) 'Vade $due',
                                if (ocur != cur)
                                  'Tahsilattan ${money(a['payment_amount'], currency: cur)}',
                              ].join(' · '),
                              style: TextStyle(fontSize: 12, color: p.ink3)),
                        ]),
                  ),
                  const SizedBox(width: 8),
                  // Tutar + "Baglantiyi kaldir" sag blokta, en fazla %45.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: c.maxWidth * 0.45),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(money(a['amount'], currency: ocur),
                                style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: p.onSurface)),
                          ),
                          if (onRelease != null)
                            Tooltip(
                              message: PaymentTerms.unlink,
                              child: TextButton(
                                  onPressed: onRelease,
                                  style: TextButton.styleFrom(
                                      foregroundColor: p.danger,
                                      minimumSize: const Size(0, 44),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8)),
                                  child: const Text('Bağlantıyı kaldır')),
                            ),
                        ]),
                  ),
                ],
              )),
    );
  }

  void _snack(BuildContext context, String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Islem sonucu: hata varsa mesaj, yoksa [ok].
  Future<void> _done(
      BuildContext context, Future<String?> op, String ok) async {
    final err = await op;
    if (!context.mounted) return;
    _snack(context, err ?? ok);
  }

  Future<void> _confirm(BuildContext context, Map<String, dynamic> pay) async {
    final cubit = context.read<PaymentDetailCubit>();
    final body = await showPaymentConfirmDialog(context,
        repo: cubit.repository,
        amount: (pay['amount'] as num?)?.toDouble() ?? 0);
    if (body == null || !context.mounted) return;
    await _done(context, cubit.confirm(body), 'Ödeme onaylandı');
  }

  Future<void> _cancel(BuildContext context, Map<String, dynamic> pay) async {
    final cubit = context.read<PaymentDetailCubit>();
    final reason =
        await showPaymentCancelDialog(context, title: paymentTitle(pay));
    if (reason == null || !context.mounted) return;
    await _done(context, cubit.cancel(reason), 'Kayıt iptal edildi');
  }

  Future<void> _release(BuildContext context, Map<String, dynamic> a) async {
    final cubit = context.read<PaymentDetailCubit>();
    final ok = await confirmAction(context,
        title: 'Taksit bağlantısı kaldırılsın mı?',
        message:
            '${a['order_code'] ?? 'Sipariş'} · ${a['seq'] ?? ''}. taksitten düşülen tutar geri alınır; taksit yeniden açık borç olur, tutar bu kayıtta açıkta (avans) kalır. Kasa ve cari değişmez.',
        confirmLabel: 'Bağlantıyı kaldır');
    if (!ok || !context.mounted) return;
    await _done(
        context, cubit.release('${a['id']}'), 'Taksit bağlantısı kaldırıldı');
  }

  Future<void> _receipt(BuildContext context) async {
    final repo = context.read<PaymentDetailCubit>().repository;
    try {
      final url = await repo.receiptUrl(id);
      final opened = await openExternalUrl(url);
      if (!opened && context.mounted) _snack(context, 'Makbuz açılamadı');
    } catch (_) {
      if (context.mounted) _snack(context, 'Makbuz açılamadı');
    }
  }
}
