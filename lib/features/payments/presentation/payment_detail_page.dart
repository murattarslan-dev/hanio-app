import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../logic/payment_detail_cubit.dart';
import '../payments_module.dart';
import 'checks_page.dart' show CheckListTile;
import 'payments_list_page.dart' show paymentMethodLabels;

class PaymentDetailPage extends StatelessWidget {
  const PaymentDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentDetailCubit(PaymentRepository(), id),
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
        final body = switch (state.status) {
          PaymentDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          PaymentDetailStatus.error => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline, color: p.danger, size: 40),
                  const SizedBox(height: 10),
                  Text(state.error ?? 'Hata',
                      style: TextStyle(
                          color: p.ink2, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          PaymentDetailStatus.loaded => _content(context, state),
        };
        final out = state.status == PaymentDetailStatus.loaded &&
            (state.payment['direction'] ?? '') == 'out';
        final title = out ? 'Ödeme' : 'Tahsilat';
        if (isWide(context)) {
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(bottom: BorderSide(color: p.line))),
              child: Row(children: [
                IconButton(
                    icon: Icon(Icons.arrow_back, color: p.onSurface),
                    onPressed: () => context.goPayments()),
                const SizedBox(width: 6),
                Text(title,
                    style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: p.onSurface)),
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          body: body,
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
            out ? 'Ödeme (çıkış)' : 'Tahsilat (giriş)',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: p.onSurface),
          ),
          const SizedBox(height: 16),
          Text('Tutar',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: p.ink3)),
          const SizedBox(height: 2),
          Text(
            money(pay['amount'], currency: cur),
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: dirColor),
          ),
          if (cur != 'TRY' && fx > 0) ...[
            const SizedBox(height: 6),
            Text('TRY karşılığı: ${money(amount * fx)}  (kur $fx)',
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
            child: Text(method,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: p.ink2)),
          ),
        ],
      ),
    );

    final infoCard = _sectionCard(
      context,
      'Bilgiler',
      _infoRows(context, [
        (out ? 'Tedarikçi' : 'Müşteri', state.customerName),
        ('Tarih', (pay['received_at'] ?? '').toString().split('T').first),
        ('Durum', pay['status']),
        ('Referans', pay['reference_no']),
        ('Not', pay['note']),
      ]),
    );

    final allocCard = _sectionCard(
      context,
      'Dağıtım (${allocs.length})',
      allocs.isEmpty
          ? [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Bir taksite dağıtılmadı (avans/serbest).',
                    style: TextStyle(fontSize: 13.5, color: p.ink3)),
              ),
            ]
          : [
              for (int i = 0; i < allocs.length; i++)
                _movementRow(
                  context,
                  icon: Icons.receipt_long_outlined,
                  label: 'Taksit ödemesi',
                  amount: money(allocs[i]['amount'], currency: cur),
                  amountColor: p.onSurface,
                  showDivider: i < allocs.length - 1,
                ),
            ],
    );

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
      if (notesCard != null) ...[notesCard, const SizedBox(height: 12)],
    ];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: infoCard),
        const SizedBox(width: 12),
        Expanded(child: allocCard),
      ]));
    } else {
      children.addAll([infoCard, const SizedBox(height: 12), allocCard]);
    }

    return ListView(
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
            title.toUpperCase(),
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
                width: 110,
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

  Widget _movementRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String amount,
    required Color amountColor,
    required bool showDivider,
  }) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: showDivider
          ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
          : null,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
                color: p.primaryTint, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 16, color: p.primaryInk),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
          ),
          Text(amount,
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: amountColor)),
        ],
      ),
    );
  }
}
