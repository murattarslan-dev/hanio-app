import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/cash_account_cubit.dart';
import '../logic/checks_cubit.dart' show checkDate;
import '../logic/transfer_math.dart';
import '../payments_module.dart';
import 'widgets/transfer_dialog.dart';

/// Kasa/hesap detayi: bakiye, odenen komisyon ozeti, "Hesaba aktar" ve
/// hareketler (tahsilat, aktarim, komisyon gideri).
class CashAccountDetailPage extends StatelessWidget {
  const CashAccountDetailPage({super.key, required this.id, this.repository});
  final String id;
  final PaymentRepository? repository;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? PaymentRepository();
    return BlocProvider(
      create: (_) => CashAccountCubit(repo, id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<CashAccountCubit>().load(),
        child: _View(repo: repo),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.repo});
  final PaymentRepository repo;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CashAccountCubit, CashAccountState>(builder: (context, s) {
      return Scaffold(
        body: switch (s.status) {
          CashAccountStatus.loading => const Center(child: CircularProgressIndicator()),
          CashAccountStatus.error =>
            HanioError(message: s.error, onRetry: () => context.read<CashAccountCubit>().load()),
          CashAccountStatus.loaded => _content(context, s),
        },
      );
    });
  }

  Future<void> _transfer(BuildContext context, CashAccountState s) async {
    final ok = await showTransferDialog(context, repo: repo, source: s.account);
    if (ok == true && context.mounted) {
      await context.read<CashAccountCubit>().load();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Aktarım kaydedildi')));
      }
    }
  }

  Future<void> _edit(BuildContext context, CashAccountState s) async {
    final cubit = context.read<CashAccountCubit>();
    final body = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _EditAccountDialog(account: s.account),
    );
    if (body == null) return;
    final err = await cubit.update(body);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _undo(BuildContext context, Map<String, dynamic> tx) async {
    final cubit = context.read<CashAccountCubit>();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aktarımı geri al'),
        content: const Text('Bu aktarım ve ona ait komisyon gideri silinecek; iki hesabın bakiyesi eski haline döner.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Geri al')),
        ],
      ),
    );
    if (yes != true) return;
    final err = await cubit.undoTransfer('${tx['ref_id']}');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Aktarım geri alındı')));
    }
  }

  Widget _content(BuildContext context, CashAccountState s) {
    final p = context.palette;
    final a = s.account;
    final type = (a['type'] ?? '').toString();
    final cur = s.currency;
    final cubit = context.read<CashAccountCubit>();

    return HanioBody(children: [
      HanioCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.primaryTint, borderRadius: BorderRadius.circular(14)),
              child: Icon(accountIcon(type), color: p.primaryInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((a['name'] ?? '').toString(),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.onSurface)),
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  HanioChip(accountTypeLabels[type] ?? type, tone: HanioTone.neutral),
                  HanioChip(a['is_liquid'] == true ? 'Vadesiz' : 'Vadeli',
                      tone: a['is_liquid'] == true ? HanioTone.teal : HanioTone.amber),
                  if (s.commissionRate > 0) HanioChip('Komisyon %${rateText(s.commissionRate)}', tone: HanioTone.amber),
                ]),
              ]),
            ),
            IconButton(
              tooltip: 'Düzenle',
              onPressed: () => _edit(context, s),
              icon: Icon(Icons.edit_outlined, color: p.ink2),
            ),
          ]),
          const SizedBox(height: 14),
          Text('Bakiye', style: TextStyle(fontSize: 12, color: p.ink3, fontWeight: FontWeight.w600)),
          Text(money(s.balance, currency: cur),
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.onSurface, letterSpacing: -0.5)),
          if (s.canTransfer) ...[
            const SizedBox(height: 14),
            HanioButton('Hesaba aktar', icon: Icons.swap_horiz, expand: true, onPressed: () => _transfer(context, s)),
          ],
        ]),
      ),
      HanioKpiGrid(tiles: [
        HanioKpiTile(label: 'Toplam giriş', value: money(s.totalIn, currency: cur)),
        HanioKpiTile(label: 'Aktarılan (net)', value: money(s.transferredOut, currency: cur)),
        HanioKpiTile(
          label: 'Ödenen komisyon${s.commissionCount > 0 ? ' · ${s.commissionCount}' : ''}',
          value: money(s.commissionTotal, currency: cur),
          valueColor: s.commissionTotal > 0 ? p.danger : null,
        ),
        HanioKpiTile(
          label: 'Ort. komisyon',
          value: s.transferredOut + s.commissionTotal > 0
              ? '%${rateText(((s.commissionTotal / (s.transferredOut + s.commissionTotal)) * 10000).round() / 100)}'
              : '—',
        ),
      ]),
      HanioSectionLabel('Hareketler · ${s.total}'),
      HanioFilterChips(
        filters: [for (final e in accountTxFilters.entries) HanioFilter(e.key, e.value)],
        selected: s.filter,
        onSelect: cubit.setFilter,
      ),
      if (s.txLoading) const LinearProgressIndicator(minHeight: 2),
      if (s.items.isEmpty && !s.txLoading)
        HanioEmptyState(
          icon: Icons.receipt_long_outlined,
          title: s.filter == 'commission' ? 'Komisyon gideri yok' : 'Hareket yok',
          subtitle: s.filter == 'commission' ? 'Bu hesaptan komisyonlu aktarım yapılmamış.' : null,
        ),
      for (final t in s.items) _TxRow(tx: t, currency: cur, onUndo: () => _undo(context, t)),
      if (s.total > CashAccountState.pageSize)
        HanioPager(
          page: s.page,
          pageSize: CashAccountState.pageSize,
          total: s.total,
          onPage: cubit.setPage,
          noun: 'hareket',
        ),
    ]);
  }
}

IconData accountIcon(String type) => switch (type) {
      'bank' => Icons.account_balance_outlined,
      'credit_card' => Icons.credit_card_outlined,
      'check_portfolio' => Icons.receipt_long_outlined,
      _ => Icons.payments_outlined,
    };

/// Tek hareket satiri. Komisyon gider olarak (kirmizi) ayri gorunur;
/// aktarim satirlari geri alinabilir, tahsilat satiri odeme detayina gider.
class _TxRow extends StatelessWidget {
  const _TxRow({required this.tx, required this.currency, required this.onUndo});
  final Map<String, dynamic> tx;
  final String currency;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ref = (tx['ref_type'] ?? '').toString();
    final out = tx['direction'] == 'out';
    final other = (tx['counterpart_account_name'] ?? '').toString();
    final customer = (tx['customer_name'] ?? '').toString();

    final (IconData icon, String title, Color bg, Color fg) = switch (ref) {
      'commission' => (Icons.percent, 'Komisyon gideri', p.dangerBg, p.danger),
      'transfer' => (
          out ? Icons.north_east : Icons.south_west,
          out ? 'Giden aktarım' : 'Gelen aktarım',
          p.primaryTint,
          p.primaryInk,
        ),
      'payment' => (
          out ? Icons.north_east : Icons.south_west,
          out ? 'Ödeme' : 'Tahsilat',
          out ? p.surfaceAlt : p.accentBg,
          out ? p.ink2 : p.accentInk,
        ),
      _ => (Icons.edit_note, (tx['description'] ?? 'Hareket').toString(), p.surfaceAlt, p.ink2),
    };

    // Karsi hesap adi alt satirin BASINDA: dar ekranda kirpilan tarih olsun, ad degil.
    final sub = <String>[
      if (ref == 'transfer' && other.isNotEmpty) out ? '→ $other' : '← $other',
      if (ref == 'commission' && tx['commission_rate'] != null) '%${rateText(tx['commission_rate'] as num?)}',
      if (ref == 'payment' && customer.isNotEmpty) customer,
      checkDate(tx['occurred_at']),
    ].where((e) => e.isNotEmpty).join(' · ');

    final amount = money(tx['amount'], currency: currency);
    return HanioListCard(
      onTap: ref == 'payment' && tx['ref_id'] != null ? () => context.goPaymentDetail('${tx['ref_id']}') : null,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 19, color: fg),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(out ? '− $amount' : '+ $amount',
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: ref == 'commission' ? p.danger : (out ? p.onSurface : p.primaryInk))),
          if (tx['balance_after'] != null)
            Text('bakiye ${money(tx['balance_after'])}', style: TextStyle(fontSize: 11, color: p.ink3)),
        ]),
        if (ref == 'transfer' || ref == 'commission')
          PopupMenuButton<String>(
            tooltip: 'İşlemler',
            icon: Icon(Icons.more_vert, size: 19, color: p.ink3),
            onSelected: (_) => onUndo(),
            itemBuilder: (_) => const [PopupMenuItem(value: 'undo', child: Text('Aktarımı geri al'))],
          ),
      ]),
    );
  }
}

/// Ad, likitlik ve varsayilan komisyon orani.
class _EditAccountDialog extends StatefulWidget {
  const _EditAccountDialog({required this.account});
  final Map<String, dynamic> account;

  @override
  State<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends State<_EditAccountDialog> {
  late final _name = TextEditingController(text: (widget.account['name'] ?? '').toString());
  late final _rate = TextEditingController(text: rateText(parseNum(widget.account['commission_rate']) ?? 0));
  late bool _liquid = widget.account['is_liquid'] == true;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _save() {
    final rate = parseNum(_rate.text) ?? 0;
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ad girin')));
      return;
    }
    if (rate < 0 || rate >= 100) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Oran 0 ile 100 arasında olmalı')));
      return;
    }
    Navigator.pop(context, {'name': _name.text.trim(), 'is_liquid': _liquid, 'commission_rate': rate});
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hesabı düzenle'),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Ad')),
          const SizedBox(height: 12),
          TextField(
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Varsayılan komisyon oranı',
              suffixText: '%',
              helperText: 'Bu hesaptan aktarımda önerilen kesinti',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Vadesiz (harcanabilir)'),
            value: _liquid,
            onChanged: (v) => setState(() => _liquid = v),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
        FilledButton(onPressed: _save, child: const Text('Kaydet')),
      ],
    );
  }
}
