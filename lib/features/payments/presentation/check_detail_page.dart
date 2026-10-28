import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/checks_cubit.dart';
import '../payments_module.dart';
import 'widgets/check_attachments.dart';

/// Cek/senet detayi: bilgiler, belgeler (foto/PDF), alindigi ve verildigi
/// odemeler; portfoydeyse "Tedarikciye ver".
class CheckDetailPage extends StatelessWidget {
  const CheckDetailPage({super.key, required this.id, this.repository});
  final String id;
  final PaymentRepository? repository;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? PaymentRepository();
    return BlocProvider(
      create: (_) => CheckDetailCubit(repo, id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<CheckDetailCubit>().load(),
        child: _View(repo: repo, id: id),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.repo, required this.id});
  final PaymentRepository repo;
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CheckDetailCubit, CheckDetailState>(
        builder: (context, s) {
      return Scaffold(
        body: switch (s.status) {
          CheckDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          CheckDetailStatus.error => HanioError(
              message: s.error,
              onRetry: () => context.read<CheckDetailCubit>().load()),
          CheckDetailStatus.loaded => _content(context, s),
        },
      );
    });
  }

  Widget _content(BuildContext context, CheckDetailState s) {
    final p = context.palette;
    final c = s.check;
    final senet = c['kind'] == 'promissory_note';
    final status = (c['status'] ?? '').toString();
    final cur = (c['currency'] ?? 'TRY').toString();
    final no = (c['check_no'] ?? '').toString();
    final due = checkDate(c['due_date']);
    final days = (c['days_to_due'] as num?)?.toInt();
    String str(String k) => (c[k] ?? '').toString();

    final rows = <(IconData, String, String)>[
      (Icons.person_outline, 'Kimden alındı', str('customer_name')),
      (Icons.badge_outlined, senet ? 'Borçlu' : 'Keşideci', str('drawer_name')),
      if (senet) (Icons.shield_outlined, 'Kefil', str('guarantor_name')),
      if (!senet) (Icons.account_balance_outlined, 'Banka', str('bank_name')),
      (Icons.event_outlined, 'Vade', due),
      if (status == 'endorsed')
        (Icons.north_east, 'Verildiği tedarikçi', str('endorsed_to_name')),
      if (status == 'endorsed')
        (
          Icons.event_available_outlined,
          'Ciro tarihi',
          checkDate(c['endorsed_at'])
        ),
    ].where((r) => r.$3.isNotEmpty).toList();

    return HanioBody(children: [
      HanioCard(
        child: Column(children: [
          Row(children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: senet ? p.accentBg : p.primaryTint,
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(
                  senet ? Icons.description_outlined : Icons.receipt_outlined,
                  color: senet ? p.accentInk : p.primaryInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${checkKindLabels[c['kind']] ?? 'Çek'}${no.isEmpty ? '' : ' $no'}',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: p.onSurface)),
                    const SizedBox(height: 4),
                    HanioChip(checkStatusLabels[status] ?? status,
                        tone: status == 'in_portfolio'
                            ? HanioTone.teal
                            : HanioTone.neutral),
                  ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(c['amount'], currency: cur),
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              if (status == 'in_portfolio' && days != null)
                Text(dueText(days),
                    style: TextStyle(
                        fontSize: 12,
                        color: days <= 7 ? p.accentInk : p.ink3,
                        fontWeight: FontWeight.w700)),
            ]),
          ]),
          if (s.canEndorse) ...[
            const SizedBox(height: 14),
            HanioButton('Tedarikçiye ver',
                icon: Icons.north_east,
                expand: true,
                onPressed: () => context.goEndorseCheck(id)),
          ],
        ]),
      ),
      HanioSectionCard(
        label: 'Bilgiler',
        child: Column(children: [
          for (var i = 0; i < rows.length; i++)
            HanioInfoRow(
                icon: rows[i].$1,
                label: rows[i].$2,
                value: rows[i].$3,
                divider: i != rows.length - 1),
        ]),
      ),
      HanioSectionCard(
        label: 'Belgeler · ${s.attachments.length}',
        child: CheckAttachmentsField(
          files: s.attachments,
          upload: repo.uploadFile,
          onAdded: (f) => context.read<CheckDetailCubit>().addAttachment(f),
          onRemove: (f) => _remove(context, f),
        ),
      ),
      if (s.payment != null || s.endorsedPayment != null)
        HanioSectionCard(
          label: 'Hareketler',
          child: Column(children: [
            if (s.payment != null)
              _payRow(context, s.payment!, 'Tahsil edildi', Icons.south_west),
            if (s.endorsedPayment != null)
              _payRow(context, s.endorsedPayment!, 'Tedarikçiye verildi',
                  Icons.north_east),
          ]),
        ),
    ]);
  }

  Future<void> _remove(BuildContext context, Map<String, dynamic> f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Belge silinsin mi?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final err = await context.read<CheckDetailCubit>().removeAttachment(f);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Widget _payRow(BuildContext context, Map<String, dynamic> pay, String label,
      IconData icon) {
    final p = context.palette;
    final date = checkDate(pay['received_at']);
    return InkWell(
      onTap: () => context.goPaymentDetail('${pay['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Icon(icon, size: 18, color: p.ink2),
          const SizedBox(width: 10),
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.onSurface))),
          Text(date, style: TextStyle(fontSize: 12.5, color: p.ink3)),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right, size: 18, color: p.ink3),
        ]),
      ),
    );
  }
}
