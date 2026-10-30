import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../bundles/bundles_module.dart';
import '../data/stock_repository.dart';
import '../logic/count_math.dart';
import '../logic/stock_cubits.dart';
import '../logic/stock_lots.dart';
import 'counts_list_page.dart' show countStatusLabels;
import 'widgets/expiry_chip.dart';

/// Sayim: her urun/parti satirina sayilan miktar girilir; fark varsa neden
/// secilir. "Tamamla" urun basina bir sayim hareketi yazar, partileri esitler.
class CountDetailPage extends StatelessWidget {
  const CountDetailPage({super.key, required this.id, this.repository});
  final String id;
  final StockRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          CountDetailCubit(repository ?? StockRepository(), id)..load(),
      child: const Scaffold(body: _Body()),
    );
  }
}

class _Body extends StatefulWidget {
  const _Body();
  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  final _q = TextEditingController();
  bool _diffOnly = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _scan() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.trim().isEmpty || !mounted) return;
    final g = parseGs1(code);
    // GS1'de lot varsa lotla, yoksa GTIN/barkodla suz.
    setState(() => _q.text = g?.lot ?? productBarcodeOf(code));
  }

  Future<void> _addLine(CountDetailCubit cubit) async {
    final picked = await showProductPicker(context,
        title: 'Sayıma ürün ekle', single: true, direction: 'purchase');
    if (picked == null || picked.isEmpty || !mounted) return;
    final prod = picked.first;
    final tracked = '${prod['tracking']}' != 'none';
    final lotC = TextEditingController();
    final qtyC = TextEditingController();
    DateTime? exp;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('${prod['name']}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (tracked) ...[
              TextField(
                  controller: lotC,
                  decoration: const InputDecoration(
                      labelText: 'Lot no (boş = lotsuz)')),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                        context: ctx,
                        initialDate: exp ?? DateTime(now.year + 1),
                        firstDate: DateTime(now.year - 10),
                        lastDate: DateTime(now.year + 30));
                    if (d != null) set(() => exp = d);
                  },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label:
                      Text(exp == null ? 'SKT (isteğe bağlı)' : dayLabel(exp)),
                ),
              ),
            ],
            TextField(
                controller: qtyC,
                autofocus: !tracked,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Sayılan miktar')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Ekle')),
          ],
        ),
      ),
    );
    final counted = parseNum(unformatInput(qtyC.text));
    final lot = lotC.text.trim();
    lotC.dispose();
    qtyC.dispose();
    if (ok != true || counted == null || !mounted) return;
    final err = await cubit.addLine('${prod['id']}',
        lotNo: lot,
        expiryDate: exp == null ? null : dayParam(exp!),
        counted: counted);
    if (err != null) _snack(err);
  }

  Future<void> _complete(CountDetailCubit cubit, CountDetailState s) async {
    final sum = countSummary(s.lines);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sayım tamamlansın mı?'),
        content: Text(
            '${sum.counted} satır sayıldı, ${sum.diffs} satırda fark var '
            '(net ${sum.net >= 0 ? '+' : ''}${qty(sum.net)}). Farklar stoğa sayım '
            'hareketi olarak işlenir; sayılmayan satırlar değişmez.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Stoğa işle')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await cubit.complete();
    _snack(err ?? 'Sayım stoğa işlendi');
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CountDetailCubit, CountDetailState>(
        builder: (context, s) {
      final cubit = context.read<CountDetailCubit>();
      if (s.loading) return const Center(child: CircularProgressIndicator());
      if (s.data == null) {
        return HanioError(message: s.error, onRetry: cubit.load);
      }
      final p = context.palette;
      final c = s.count;
      final lines = s.lines;
      final sum = countSummary(lines);
      final shown = lines
          .where((l) =>
              countLineMatches(l, _q.text) &&
              (!_diffOnly || (countDiff(l) ?? 0) != 0))
          .toList();
      final st = '${c['status']}';
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: HanioBody(children: [
            HanioCard(
              child: Row(children: [
                const HanioAvatar('',
                    icon: Icons.fact_check_outlined, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c['warehouse_name'] ?? ''}',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: p.onSurface)),
                        Text(
                            '${c['code'] ?? ''} · ${dayLabel(parseDay(c['created_at']))}',
                            style: TextStyle(fontSize: 12.5, color: p.ink3)),
                      ]),
                ),
                HanioChip(countStatusLabels[st] ?? st,
                    tone: st == 'draft' ? HanioTone.amber : HanioTone.teal),
              ]),
            ),
            HanioKpiGrid(columns: 3, tiles: [
              HanioKpiTile(
                  label: 'Sayılan', value: '${sum.counted}/${sum.lines}'),
              HanioKpiTile(
                  label: 'Farklı satır',
                  value: '${sum.diffs}',
                  valueColor: sum.diffs > 0 ? p.accentInk : null),
              HanioKpiTile(
                  label: 'Net fark',
                  value: '${sum.net > 0 ? '+' : ''}${qty(sum.net)}',
                  valueColor: sum.net < 0 ? p.danger : null),
            ]),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _q,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Ürün, stok kodu, barkod ya da lot ara',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: IconButton(
                        tooltip: 'Barkod okut',
                        icon: const Icon(Icons.qr_code_scanner, size: 20),
                        onPressed: _scan),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                  selected: _diffOnly,
                  onSelected: (v) => setState(() => _diffOnly = v),
                  label: const Text('Farklılar')),
            ]),
            HanioSectionCard(
              label: 'Sayım listesi · ${shown.length}',
              child: Column(children: [
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('Satır yok',
                        style: TextStyle(fontSize: 13.5, color: p.ink3)),
                  ),
                for (var i = 0; i < shown.length; i++)
                  _CountRow(
                    key: ValueKey(shown[i]['id']),
                    line: shown[i],
                    editable: s.draft,
                    last: i == shown.length - 1,
                    onChanged: (v, reason) => cubit
                        .setCounted('${shown[i]['id']}', v, reason: reason),
                  ),
              ]),
            ),
            if (s.draft)
              Wrap(spacing: 8, runSpacing: 8, children: [
                HanioButton('Kaydet',
                    icon: Icons.save_outlined,
                    tone: HanioTone.neutral,
                    onPressed: s.busy || s.edits.isEmpty
                        ? null
                        : () async {
                            final err = await cubit.save();
                            _snack(err ?? 'Sayım kaydedildi');
                          }),
                HanioButton('Ürün / parti ekle',
                    icon: Icons.add,
                    tone: HanioTone.neutral,
                    onPressed: s.busy ? null : () => _addLine(cubit)),
                HanioButton('Sayımı iptal et',
                    icon: Icons.close,
                    tone: HanioTone.neutral,
                    onPressed: s.busy
                        ? null
                        : () async {
                            final err = await cubit.cancel();
                            if (err != null) _snack(err);
                          }),
              ]),
            if (s.draft)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: s.busy || sum.counted == 0
                      ? null
                      : () => _complete(cubit, s),
                  icon: const Icon(Icons.task_alt),
                  label: const Text('Tamamla ve stoğa işle'),
                ),
              ),
          ]),
        ),
      );
    });
  }
}

class _CountRow extends StatefulWidget {
  const _CountRow(
      {super.key,
      required this.line,
      required this.editable,
      required this.last,
      required this.onChanged});
  final Map<String, dynamic> line;
  final bool editable;
  final bool last;
  final void Function(double? counted, String? reason) onChanged;

  @override
  State<_CountRow> createState() => _CountRowState();
}

class _CountRowState extends State<_CountRow> {
  late final _c = TextEditingController(
      text: widget.line['counted'] == null
          ? ''
          : numToInput(widget.line['counted']));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = widget.line;
    final diff = countDiff(l);
    final lot = '${l['lot_no'] ?? ''}';
    final exp = parseDay(l['expiry_date']);
    final tracked = '${l['tracking']}' != 'none';
    final reason = l['reason'] as String?;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: widget.last
          ? null
          : BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${l['product_name'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              const SizedBox(height: 3),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if ('${l['product_sku'] ?? ''}'.isNotEmpty)
                  Text('${l['product_sku']}',
                      style: TextStyle(fontSize: 11.5, color: p.ink3)),
                if (lot.isNotEmpty)
                  LotChip(label: 'Lot $lot', expiry: exp)
                else if (tracked)
                  const HanioChip('Lotsuz', tone: HanioTone.neutral),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Beklenen', style: TextStyle(fontSize: 11, color: p.ink3)),
            Text(qty(l['expected']),
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: p.ink2)),
          ]),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: TextField(
              controller: _c,
              enabled: widget.editable,
              textAlign: TextAlign.right,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (v) => widget.onChanged(
                  v.trim().isEmpty ? null : parseNum(unformatInput(v)), reason),
              decoration:
                  const InputDecoration(isDense: true, hintText: 'Sayılan'),
            ),
          ),
        ]),
        if (diff != null && diff != 0) ...[
          const SizedBox(height: 6),
          Row(children: [
            HanioChip('Fark ${diff > 0 ? '+' : ''}${qty(diff)}',
                tone: diff < 0 ? HanioTone.danger : HanioTone.amber),
            const Spacer(),
            if (widget.editable)
              DropdownButton<String>(
                value: reason,
                hint: const Text('Neden'),
                isDense: true,
                underline: const SizedBox.shrink(),
                items: [
                  for (final e in stockReasonLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) =>
                    widget.onChanged(parseNum(unformatInput(_c.text)), v),
              )
            else if (reason != null)
              Text(stockReasonLabels[reason] ?? reason,
                  style: TextStyle(fontSize: 12.5, color: p.ink3)),
          ]),
        ],
      ]),
    );
  }
}
