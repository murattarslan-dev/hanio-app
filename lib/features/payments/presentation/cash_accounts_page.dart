import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_error.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../data/payment_repository.dart';
import '../logic/cash_account_cubit.dart';
import '../logic/cash_totals.dart';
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

  /// Veri varken (geri donus, asagi cekme) liste spinner'a donmez.
  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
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
              // Asagi cekip yenileme; bos/hata durumunda da kaydirilabilir.
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
                    children: _error != null && _items.isEmpty
                        ? [
                            const SizedBox(height: 60),
                            HanioError(message: _error, onRetry: _load),
                          ]
                        : _items.isEmpty
                            ? [_buildEmpty()]
                            : [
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
      ),
    );
  }

  /// Toplam bakiye: para birimi basina ayri (farkli birimler toplanmaz).
  Widget _buildTotalBand(AppPalette p) {
    final totals = cashTotalsByCurrency(_items);
    final multi = totals.length > 1;
    return Container(
      key: const ValueKey('cash-total-band'),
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
              Icon(Icons.account_balance_wallet_outlined,
                  size: 15, color: p.onPrimary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  multi
                      ? 'Toplam bakiye · para birimine göre'
                      : 'Toplam bakiye · ${_items.length} kasa',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.onPrimary.withValues(alpha: 0.86),
                  ),
                ),
              ),
            ],
          ),
          for (final t in totals) ...[
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                money(t.total, currency: t.currency),
                style: TextStyle(
                  fontSize: multi ? 22 : 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: p.onPrimary,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${multi ? '${t.count} kasa · ' : ''}vadesiz ${money(t.liquid, currency: t.currency)} · '
              'vadeli ${money(t.term, currency: t.currency)}',
              style: TextStyle(
                  fontSize: 12, color: p.onPrimary.withValues(alpha: 0.84)),
            ),
          ],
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
                                      bg: p.surfaceAlt, fg: p.ink2),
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

  Widget _buildEmpty() => Padding(
        padding: const EdgeInsets.only(top: 40),
        child: HanioEmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Henüz kasa yok',
          subtitle: 'Nakit, banka veya kredi kartı (POS) kasası ekleyin.',
          action: FilledButton.icon(
              onPressed: _openCreate,
              icon: const Icon(Icons.add),
              label: const Text('Kasa ekle')),
        ),
      );
}

/// Yeni kasa penceresi (kasa listesi ve odeme formundaki "Kasa ekle").
/// Kaydedilince true.
Future<bool?> showNewCashAccountDialog(
        BuildContext context, PaymentRepository repo) =>
    showDialog<bool>(
        context: context,
        // Yanlislikla disari dokunup girilenleri kaybetme.
        barrierDismissible: false,
        builder: (_) => _AccountForm(repo: repo));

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

  String? _nameError;
  String? _rateError;

  /// API hatasi diyalog icinde (SnackBar diyalogun arkasinda kalir).
  String? _error;

  bool get _dirty =>
      _name.text.trim().isNotEmpty ||
      _type != 'cash' ||
      _currency != 'TRY' ||
      (parseNum(_rate.text) ?? 0) != 0 ||
      (int.tryParse(_days.text.trim()) ?? 0) != 0;

  Future<void> _close() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.pop(context);
  }

  Future<void> _submit() async {
    setState(() {
      _nameError = requiredText(_name.text, message: 'Kasa adı gir');
      _rateError = _liquid ? null : percentText(_rate.text);
      if (_rateError == null &&
          !_liquid &&
          (parseNum(_rate.text) ?? 0) >= 100) {
        _rateError = '100\'den küçük olmalı';
      }
      _error = null;
    });
    if (_nameError != null || _rateError != null) return;
    final rate = _liquid ? 0.0 : (parseNum(_rate.text) ?? 0);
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
        setState(() {
          _submitting = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: const Text('Yeni kasa'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: _name,
                autofocus: true,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
                decoration: InputDecoration(
                    labelText: 'Ad',
                    hintText: 'Örn. Merkez kasa, Ziraat TRY',
                    errorText: _nameError)),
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
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Vade (bloke)',
                  suffixText: 'gün',
                  helperMaxLines: 2,
                  helperText:
                      'Tahsilat kaç gün sonra hesaba geçer (örn. POS için 30)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _rate,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_rateError != null) setState(() => _rateError = null);
                },
                decoration: InputDecoration(
                    labelText: 'Komisyon oranı',
                    suffixText: '%',
                    errorText: _rateError),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    style: TextStyle(color: p.danger, fontSize: 13)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : _close,
            child: const Text('Vazgeç')),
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
