import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_error.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../logic/cash_account_cubit.dart';
import '../logic/transfer_math.dart';
import '../payments_module.dart';
import 'cash_account_detail_page.dart' show accountIcon;

class CashAccountsPage extends StatefulWidget {
  const CashAccountsPage({super.key, this.repository});

  /// Verilmezse API'ye giden [PaymentRepository] (testte mock).
  final PaymentRepository? repository;

  @override
  State<CashAccountsPage> createState() => _CashAccountsPageState();
}

class _CashAccountsPageState extends State<CashAccountsPage> {
  late final _repo = widget.repository ?? PaymentRepository();
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _repo.cashAccounts();
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _openCreate() async {
    final ok = await showNewCashAccountDialog(context, _repo);
    if (ok == true) _load();
  }

  double _totalBalance({bool? liquid}) {
    var total = 0.0;
    for (final a in _items) {
      if (liquid != null && (a['is_liquid'] == true) != liquid) continue;
      total += parseNum(a['balance']) ?? 0;
    }
    return total;
  }

  String _totalCurrency() {
    final set = _items
        .map((a) => (a['currency'] ?? '').toString())
        .where((c) => c.isNotEmpty)
        .toSet();
    return set.length == 1 ? set.first : 'TRY';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      // Mobilde "Ekle" kabuk appbar'inda; geniste (appbar yok) FAB.
      floatingActionButton: isWide(context)
          ? FloatingActionButton(
              onPressed: _openCreate, child: const Icon(Icons.add))
          : null,
      body: ShellAppBarActions(
        actions: () => [ShellAddAction(onPressed: _openCreate)],
        // Hesap detayindan (aktarim sonrasi) donunce bakiyeler tazelensin.
        child: RouteReloadListener(
          onReappear: (_) => _load(),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _buildError(p)
                  : _items.isEmpty
                      ? _buildEmpty(p)
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
                          children: [
                            _buildTotalBand(p),
                            const SizedBox(height: 14),
                            for (final a in _items) ...[
                              _buildCard(p, a),
                              const SizedBox(height: 10),
                            ],
                          ],
                        ),
        ),
      ),
    );
  }

  Widget _buildTotalBand(AppPalette p) {
    return Container(
      decoration: BoxDecoration(
        color: p.primary,
        borderRadius: BorderRadius.circular(18),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined,
                  size: 15, color: Colors.white),
              const SizedBox(width: 7),
              Text(
                'Toplam Bakiye',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.82),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(_totalBalance(), currency: _totalCurrency()),
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${_items.length} kasa · vadesiz ${money(_totalBalance(liquid: true))} · '
            'vadeli ${money(_totalBalance(liquid: false))}',
            style: TextStyle(
                fontSize: 12, color: Colors.white.withValues(alpha: 0.78)),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(AppPalette p, Map<String, dynamic> a) {
    final type = (a['type'] ?? '').toString();
    final typeLabel = accountTypeLabels[type] ?? (type.isEmpty ? 'Kasa' : type);
    final isLiquid = a['is_liquid'] == true;
    final rate = parseNum(a['commission_rate']) ?? 0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.goCashAccountDetail('${a['id']}'),
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
              builder: (context, box) => Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: p.primaryTint,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(accountIcon(type),
                            size: 22, color: p.primaryInk),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (a['name'] ?? '').toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: p.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _chip(p, typeLabel,
                                    bg: p.primaryTint, fg: p.primaryInk),
                                isLiquid
                                    ? _chip(p, 'Vadesiz',
                                        bg: p.accentBg, fg: p.accentInk)
                                    : _chip(p, 'Vadeli',
                                        bg: p.surfaceAlt, fg: p.ink2),
                                if (rate > 0)
                                  _chip(p, 'Komisyon %${rateText(rate)}',
                                      bg: p.dangerBg, fg: p.danger),
                                if (cashOwnerLabel(a) case final owner?)
                                  _chip(p, owner, bg: p.surfaceAlt, fg: p.ink2),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Bakiye en fazla %40; uzun tutar kasa adini sikistirmaz.
                      ConstrainedBox(
                        constraints:
                            BoxConstraints(maxWidth: box.maxWidth * 0.4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                money(a['balance'],
                                    currency: (a['currency'] ?? '').toString()),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: p.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text('bakiye',
                                style: TextStyle(fontSize: 11, color: p.ink3)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right, size: 20, color: p.ink3),
                    ],
                  )),
        ),
      ),
    );
  }

  Widget _chip(AppPalette p, String text,
      {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _buildEmpty(AppPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 116),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line2),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.account_balance_wallet_outlined,
                  size: 34, color: p.ink3),
              const SizedBox(height: 12),
              Text(
                'Kasa yok',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                'Nakit, banka veya kredi kartı kasası ekleyin.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.ink3),
              ),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _openCreate, child: const Text('Kasa ekle')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError(AppPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 34, color: p.danger),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Bir hata oluştu',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.ink2),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _load, child: const Text('Tekrar dene')),
          ],
        ),
      ),
    );
  }
}

/// Yeni kasa penceresi (kasa listesi ve odeme formundaki "Kasa ekle").
/// Kaydedilince true.
Future<bool?> showNewCashAccountDialog(
        BuildContext context, PaymentRepository repo) =>
    showDialog<bool>(
        context: context, builder: (_) => _AccountForm(repo: repo));

class _AccountForm extends StatefulWidget {
  const _AccountForm({required this.repo});
  final PaymentRepository repo;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _name = TextEditingController();
  final _rate = TextEditingController(text: '0');
  final _days = TextEditingController(text: '0');
  String _type = 'cash';
  String _currency = 'TRY';
  bool _liquid = true;
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Ad gir')));
      return;
    }
    final rate = parseNum(_rate.text) ?? 0;
    if (rate < 0 || rate >= 100) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Oran 0 ile 100 arasında olmalı')));
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.repo.createCashAccount({
        'name': _name.text.trim(),
        'type': _type,
        'currency': _currency,
        'is_liquid': _liquid,
        'commission_rate': rate,
        if (!_liquid) 'maturity_days': int.tryParse(_days.text.trim()) ?? 0,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni kasa'),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Ad')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Tip'),
                items: [
                  for (final e in accountTypeLabels.entries)
                    DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value,
                            maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
                // Kredi karti tahsilati vadeye kadar harcanamaz: varsayilan vadeli.
                onChanged: (v) => setState(() {
                  _type = v ?? 'cash';
                  _liquid =
                      _type != 'credit_card' && _type != 'check_portfolio';
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _currency,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Döviz'),
                items: const [
                  DropdownMenuItem(value: 'TRY', child: Text('TRY')),
                  DropdownMenuItem(value: 'USD', child: Text('USD')),
                  DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                ],
                onChanged: (v) => setState(() => _currency = v ?? 'TRY'),
              ),
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Vadesiz (harcanabilir)'),
            value: _liquid,
            onChanged: (v) => setState(() => _liquid = v),
          ),
          if (!_liquid) ...[
            TextField(
              controller: _days,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Vade',
                suffixText: 'gün',
                helperText:
                    'Tahsilat kaç gün sonra çekilebilir (örn. POS için 30)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rate,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Komisyon oranı', suffixText: '%'),
            ),
          ],
        ]),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Iptal')),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}

/// Temsilci kasasi etiketi ("Temsilci: Ali"); sahipsiz kasada null.
String? cashOwnerLabel(Map<String, dynamic> a) {
  final id = (a['owner_user_id'] ?? '').toString();
  if (id.isEmpty) return null;
  final name = (a['owner_name'] ?? '').toString();
  return 'Temsilci: ${name.isEmpty ? '—' : name}';
}
