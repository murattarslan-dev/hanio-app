import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';

const _accountTypeLabels = {
  'cash': 'Nakit kasa',
  'bank': 'Banka',
  'credit_card': 'Kredi Karti',
  'check_portfolio': 'Cek portfoyu',
};

class CashAccountsPage extends StatefulWidget {
  const CashAccountsPage({super.key});

  @override
  State<CashAccountsPage> createState() => _CashAccountsPageState();
}

class _CashAccountsPageState extends State<CashAccountsPage> {
  final _repo = PaymentRepository();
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
    final ok = await showDialog<bool>(context: context, builder: (_) => _AccountForm(repo: _repo));
    if (ok == true) _load();
  }

  IconData _iconFor(String type) => switch (type) {
        'bank' => Icons.account_balance_outlined,
        'credit_card' => Icons.credit_card_outlined,
        'check_portfolio' => Icons.receipt_long_outlined,
        _ => Icons.payments_outlined,
      };

  double _totalBalance() {
    var total = 0.0;
    for (final a in _items) {
      final b = a['balance'];
      if (b is num) {
        total += b.toDouble();
      } else {
        total += double.tryParse('$b') ?? 0;
      }
    }
    return total;
  }

  String _totalCurrency() {
    final set = _items.map((a) => (a['currency'] ?? '').toString()).where((c) => c.isNotEmpty).toSet();
    return set.length == 1 ? set.first : 'TRY';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      // Mobilde "Ekle" kabuk appbar'inda; geniste (appbar yok) FAB.
      floatingActionButton: isWide(context) ? FloatingActionButton(onPressed: _openCreate, child: const Icon(Icons.add)) : null,
      body: ShellAppBarActions(
        actions: () => [ShellAddAction(onPressed: _openCreate)],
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
              const Icon(Icons.account_balance_wallet_outlined, size: 15, color: Colors.white),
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
          Text(
            money(_totalBalance(), currency: _totalCurrency()),
            style: const TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${_items.length} kasa · tüm hesaplar',
            style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.78)),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(AppPalette p, Map<String, dynamic> a) {
    final type = (a['type'] ?? '').toString();
    final typeLabel = _accountTypeLabels[type] ?? (type.isEmpty ? 'Kasa' : type);
    final isLiquid = a['is_liquid'] == true;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.primaryTint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(_iconFor(type), size: 22, color: p.primaryInk),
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
                    _chip(p, typeLabel, bg: p.primaryTint, fg: p.primaryInk),
                    if (isLiquid) _chip(p, 'Likit', bg: p.accentBg, fg: p.accentInk),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                money(a['balance'], currency: (a['currency'] ?? '').toString()),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text('bakiye', style: TextStyle(fontSize: 11, color: p.ink3)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(AppPalette p, String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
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
              Icon(Icons.account_balance_wallet_outlined, size: 34, color: p.ink3),
              const SizedBox(height: 12),
              Text(
                'Kasa yok',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                'Nakit, banka veya kredi kartı kasası ekleyin.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.ink3),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _openCreate, child: const Text('Kasa ekle')),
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

class _AccountForm extends StatefulWidget {
  const _AccountForm({required this.repo});
  final PaymentRepository repo;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _name = TextEditingController();
  String _type = 'cash';
  String _currency = 'TRY';
  bool _liquid = true;
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ad gir')));
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.repo.createCashAccount({
        'name': _name.text.trim(),
        'type': _type,
        'currency': _currency,
        'is_liquid': _liquid,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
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
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Ad')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Tip'),
                items: [
                  for (final e in _accountTypeLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'cash'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _currency,
                decoration: const InputDecoration(labelText: 'Doviz'),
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
            title: const Text('Likit (harcanabilir)'),
            value: _liquid,
            onChanged: (v) => setState(() => _liquid = v),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context), child: const Text('Iptal')),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}
