import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/payment_repository.dart';
import '../../logic/card_terms.dart';
import '../../logic/transfer_math.dart' show rateText;

/// POS (kredi karti) hesabinin taksit komisyon tablosu: taksit -> oran + bloke.
/// "Düzenle" alt paneli tum tabloyu kaydeder (gecmis tahsilatlar etkilenmez).
class PosRatesCard extends StatefulWidget {
  const PosRatesCard({super.key, required this.accountId, required this.repo});
  final String accountId;
  final PaymentRepository repo;

  @override
  State<PosRatesCard> createState() => _PosRatesCardState();
}

class _PosRatesCardState extends State<PosRatesCard> {
  List<PosRate> _rates = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.repo.posRates(widget.accountId);
      if (!mounted) return;
      setState(() {
        _rates = r;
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

  Future<void> _edit() async {
    final saved = await showModalBottomSheet<List<PosRate>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => _PosRatesSheet(
          repo: widget.repo, accountId: widget.accountId, initial: _rates),
    );
    if (saved != null && mounted) {
      setState(() => _rates = saved);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Taksit tablosu kaydedildi')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget cell(String t,
            {bool head = false, TextAlign align = TextAlign.left}) =>
        Expanded(
          child: Text(t,
              textAlign: align,
              style: TextStyle(
                  fontSize: head ? 11.5 : 13.5,
                  fontWeight: head ? FontWeight.w800 : FontWeight.w600,
                  letterSpacing: head ? .4 : 0,
                  color: head ? p.ink3 : p.onSurface)),
        );
    return HanioSectionCard(
      label: 'Taksit komisyon tablosu',
      action: TextButton(
          key: const ValueKey('pos-rates-edit'),
          onPressed: _loading ? null : _edit,
          child: const Text('Düzenle')),
      child: _loading
          ? const LinearProgressIndicator(minHeight: 2)
          : _error != null
              ? Text(_error!, style: TextStyle(color: p.danger))
              : _rates.isEmpty
                  ? Text(
                      'Tablo yok: kartla tahsilat hesabın varsayılan oranı ve vadesiyle tek çekim işlenir.',
                      style: TextStyle(fontSize: 13.5, color: p.ink2))
                  : Column(children: [
                      Row(children: [
                        cell('TAKSİT', head: true),
                        cell('KOMİSYON', head: true, align: TextAlign.right),
                        cell('HESABA GEÇİŞ',
                            head: true, align: TextAlign.right),
                      ]),
                      const SizedBox(height: 6),
                      for (final r in _rates)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            cell(installmentLabel(r.installments)),
                            cell('%${rateText(r.commissionRate)}',
                                align: TextAlign.right),
                            cell('${r.maturityDays} gün',
                                align: TextAlign.right),
                          ]),
                        ),
                    ]),
    );
  }
}

class _Row {
  _Row(PosRate r)
      : inst = TextEditingController(text: '${r.installments}'),
        rate = TextEditingController(text: rateText(r.commissionRate)),
        days = TextEditingController(text: '${r.maturityDays}');
  final TextEditingController inst;
  final TextEditingController rate;
  final TextEditingController days;

  PosRate get value => PosRate(
        installments: int.tryParse(inst.text.trim()) ?? 0,
        commissionRate: parseNum(rate.text) ?? -1,
        maturityDays: int.tryParse(days.text.trim()) ?? -1,
      );

  void dispose() {
    inst.dispose();
    rate.dispose();
    days.dispose();
  }
}

class _PosRatesSheet extends StatefulWidget {
  const _PosRatesSheet(
      {required this.repo, required this.accountId, required this.initial});
  final PaymentRepository repo;
  final String accountId;
  final List<PosRate> initial;

  @override
  State<_PosRatesSheet> createState() => _PosRatesSheetState();
}

class _PosRatesSheetState extends State<_PosRatesSheet> {
  late final List<_Row> _rows;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rows = [
      for (final r in (widget.initial.isEmpty
          ? const [
              PosRate(installments: 1, maturityDays: 30),
              PosRate(installments: 3, maturityDays: 30),
              PosRate(installments: 6, maturityDays: 30),
            ]
          : widget.initial))
        _Row(r)
    ];
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _add() {
    final last = _rows.isEmpty ? 0 : (_rows.last.value.installments);
    setState(() => _rows.add(_Row(PosRate(
        installments: last + 3 > maxCardInstallments ? last + 1 : last + 3,
        maturityDays: 30))));
  }

  Future<void> _save() async {
    final rows = [for (final r in _rows) r.value];
    final err = validatePosRates(rows);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.repo.savePosRates(widget.accountId, rows);
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    InputDecoration dec(String label, {String? suffix}) =>
        InputDecoration(labelText: label, suffixText: suffix, isDense: true);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Taksit komisyon tablosu',
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: p.onSurface)),
        const SizedBox(height: 4),
        Text(
            'Bankanın taksit sayısına göre kestiği oran ve paranın hesaba geçiş süresi.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: p.ink3)),
        const SizedBox(height: 14),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            for (var i = 0; i < _rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Expanded(
                      child: TextField(
                          key: ValueKey('pos-inst-$i'),
                          controller: _rows[i].inst,
                          keyboardType: TextInputType.number,
                          decoration: dec('Taksit'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          key: ValueKey('pos-rate-$i'),
                          controller: _rows[i].rate,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: dec('Komisyon', suffix: '%'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          key: ValueKey('pos-days-$i'),
                          controller: _rows[i].days,
                          keyboardType: TextInputType.number,
                          decoration: dec('Bloke', suffix: 'gün'))),
                  IconButton(
                    tooltip: 'Satırı sil',
                    onPressed: () =>
                        setState(() => _rows.removeAt(i).dispose()),
                    icon: Icon(Icons.close, color: p.ink3),
                  ),
                ]),
              ),
          ]),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: _rows.length >= maxCardInstallments ? null : _add,
              icon: const Icon(Icons.add),
              label: const Text('Taksit ekle')),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_error!, style: TextStyle(color: p.danger)),
          ),
        HanioButton(_saving ? 'Kaydediliyor…' : 'Kaydet',
            key: const ValueKey('pos-rates-save'),
            icon: Icons.check,
            expand: true,
            onPressed: _saving ? null : _save),
      ]),
    );
  }
}
