import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:flutter/services.dart';

import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../bundles/bundles_module.dart';
import '../data/stock_repository.dart';
import '../logic/count_math.dart';
import '../logic/stock_cubits.dart';
import '../logic/stock_lots.dart';
import 'counts_list_page.dart' show countStatusLabel;
import 'widgets/expiry_chip.dart';
import '../../../l10n/l10n.dart';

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

  /// Surekli okutma: koda uyan satirin sayilan miktari +1 artar. Sayimda
  /// olmayan kodlar okutma bitince "Ekle" onerisiyle bildirilir.
  Future<void> _scan(CountDetailCubit cubit) async {
    final missing = <String>[];
    final l10n = context.l10n;
    await showContinuousScanner(context, title: l10n.stockCountScanTitle,
        onCode: (code) async {
      final s = cubit.state;
      if (!s.draft) return l10n.stockCountScanCompleted;
      var targets = countScanTargets(s.lines, code);
      if (targets.isEmpty) {
        if (!missing.contains(code)) missing.add(code);
        return l10n.stockCountScanNotInCount(productBarcodeOf(code));
      }
      if (targets.length > 1) {
        final pick = await _chooseLine(targets);
        if (pick == null) return l10n.stockCountScanNoLine;
        targets = [pick];
      }
      final t = targets.first;
      cubit.setCounted('${t['id']}', countScanIncrement(t),
          reason: t['reason'] as String?);
      return null;
    });
    if (!mounted || missing.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: Text(missing.length == 1
          ? l10n.stockCountScanMissingOne(productBarcodeOf(missing.first))
          : l10n.stockCountScanMissingMany(missing.length)),
      action: SnackBarAction(
          label: l10n.stockCountAdd,
          onPressed: () {
            if (mounted) _addLine(cubit);
          }),
    ));
  }

  /// Ayni urunun birden cok parti satiri: hangisine sayilsin?
  Future<Map<String, dynamic>?> _chooseLine(List<Map<String, dynamic>> lines) =>
      showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(ctx.l10n.stockCountPickLot),
          children: [
            for (final l in lines)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, l),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text([
                    '${l['product_name'] ?? ctx.l10n.stockProductFallback}',
                    '${l['lot_no'] ?? ''}'.isEmpty
                        ? ctx.l10n.stockLotless
                        : ctx.l10n.stockLotLabel('${l['lot_no']}'),
                    ctx.l10n.stockCountedValue(qty(l['counted'] ?? 0)),
                  ].join(' · ')),
                ),
              ),
          ],
        ),
      );

  Future<void> _addLine(CountDetailCubit cubit) async {
    final picked = await showProductPicker(context,
        title: context.l10n.stockCountAddProduct,
        single: true,
        direction: 'purchase');
    if (picked == null || picked.isEmpty || !mounted) return;
    final prod = picked.first;
    final tracked = '${prod['tracking']}' != 'none';
    final lotC = TextEditingController();
    final qtyC = TextEditingController();
    DateTime? exp;
    double? valid() {
      final t = qtyC.text.trim();
      if (t.isEmpty) return null;
      final v = parseNum(unformatInput(t));
      return v == null || v < 0 ? null : v;
    }

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('${prod['name']}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (tracked) ...[
              TextField(
                  controller: lotC,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                      labelText: ctx.l10n.stockCountLotNoLabel)),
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
                  label: Text(exp == null
                      ? ctx.l10n.stockExpiryOptional
                      : dayText(exp)),
                ),
              ),
            ],
            TextField(
                controller: qtyC,
                autofocus: !tracked,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                ],
                textInputAction: TextInputAction.done,
                onChanged: (_) => set(() {}),
                onSubmitted: (_) {
                  if (valid() != null) Navigator.pop(ctx, true);
                },
                decoration: InputDecoration(
                    labelText: ctx.l10n.stockCountCountedLabel,
                    errorText: qtyC.text.trim().isNotEmpty && valid() == null
                        ? ctx.l10n.stockInvalidQty
                        : null)),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(ctx.l10n.commonCancelForm)),
            FilledButton(
                onPressed:
                    valid() == null ? null : () => Navigator.pop(ctx, true),
                child: Text(ctx.l10n.stockCountAdd)),
          ],
        ),
      ),
    );
    final counted = valid();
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
    final missing = countLinesMissingReason(s.lines);
    final p = context.palette;
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.stockCountCompleteTitle,
      confirmLabel: l10n.stockCountCompleteConfirm,
      destructive: false,
      content: SingleChildScrollView(
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                  l10n.stockCountCompleteMessage(sum.counted, sum.diffs,
                      '${sum.net >= 0 ? '+' : ''}${qty(sum.net)}'),
                  style: TextStyle(color: p.ink2, height: 1.4)),
              if (missing.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(l10n.stockCountMissingReason(missing.length),
                    style: TextStyle(
                        color: p.accentInk, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final l in missing.take(8))
                  Text(
                      '• ${l['product_name'] ?? l10n.stockProductFallback}'
                      '${'${l['lot_no'] ?? ''}'.isEmpty ? '' : ' · ${l10n.stockLotLabel('${l['lot_no']}')}'}'
                      ' (${(countDiff(l) ?? 0) > 0 ? '+' : ''}${qty(countDiff(l))})',
                      style: context.type.bodySm),
                if (missing.length > 8)
                  Text(l10n.stockCountMoreLines(missing.length - 8),
                      style: context.type.bodySm.copyWith(color: p.ink3)),
              ],
            ]),
      ),
    );
    if (!ok || !mounted) return;
    final err = await cubit.complete();
    _snack(err ?? l10n.stockCountCompleted);
  }

  Future<void> _cancel(CountDetailCubit cubit) async {
    final l10n = context.l10n;
    final ok = await confirmAction(context,
        title: l10n.stockCountCancelTitle,
        message: l10n.stockCountCancelMessage,
        confirmLabel: l10n.stockCountCancelButton);
    if (!ok || !mounted) return;
    final err = await cubit.cancel();
    _snack(err ?? l10n.stockCountCancelled);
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
      final code = '${s.count['code'] ?? ''}';
      return ShellTitle(
        title: code.isEmpty ? null : code,
        child: UnsavedChangesGuard(
          dirty: s.draft && s.edits.isNotEmpty,
          child: _content(context, cubit, s),
        ),
      );
    });
  }

  Widget _content(
      BuildContext context, CountDetailCubit cubit, CountDetailState s) {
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
    final l10n = context.l10n;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: HanioBody(children: [
          HanioCard(
            child: Row(children: [
              const HanioAvatar('', icon: Icons.fact_check_outlined, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${c['warehouse_name'] ?? ''}',
                          style: context.type.subtitle),
                      Text('${c['code'] ?? ''} · ${dayText(c['created_at'])}',
                          style: context.type.label.copyWith(
                              fontWeight: FontWeight.w400, color: p.ink3)),
                    ]),
              ),
              HanioChip(countStatusLabel(l10n, st),
                  tone: st == 'draft' ? HanioTone.amber : HanioTone.teal),
            ]),
          ),
          HanioKpiGrid(columns: 3, tiles: [
            HanioKpiTile(
                label: l10n.stockCountKpiCounted,
                value: '${sum.counted}/${sum.lines}'),
            HanioKpiTile(
                label: l10n.stockCountKpiDiffLines,
                value: '${sum.diffs}',
                valueColor: sum.diffs > 0 ? p.accentInk : null),
            HanioKpiTile(
                label: l10n.stockCountKpiNet,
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
                  hintText: l10n.stockCountSearchHint,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: IconButton(
                      tooltip: l10n.stockScanBarcode,
                      icon: const Icon(Icons.qr_code_scanner, size: 20),
                      onPressed:
                          s.draft && !s.busy ? () => _scan(cubit) : null),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilterChip(
                selected: _diffOnly,
                onSelected: (v) => setState(() => _diffOnly = v),
                label: Text(l10n.stockCountDiffOnly)),
          ]),
          HanioSectionCard(
            label: l10n.stockCountListSection(shown.length),
            child: Column(children: [
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(l10n.stockCountNoLines,
                      style: context.type.bodySm.copyWith(color: p.ink3)),
                ),
              for (var i = 0; i < shown.length; i++)
                _CountRow(
                  key: ValueKey(shown[i]['id']),
                  line: shown[i],
                  editable: s.draft,
                  last: i == shown.length - 1,
                  onChanged: (v, reason) =>
                      cubit.setCounted('${shown[i]['id']}', v, reason: reason),
                ),
            ]),
          ),
          if (s.draft)
            Wrap(spacing: 8, runSpacing: 8, children: [
              HanioButton(l10n.commonSave,
                  icon: Icons.save_outlined,
                  tone: HanioTone.neutral,
                  loading: s.busy,
                  onPressed: s.busy || s.edits.isEmpty
                      ? null
                      : () async {
                          final err = await cubit.save();
                          _snack(err ?? l10n.stockCountSaved);
                        }),
              HanioButton(l10n.stockCountAddLine,
                  icon: Icons.add,
                  tone: HanioTone.neutral,
                  onPressed: s.busy ? null : () => _addLine(cubit)),
              HanioButton(l10n.stockCountCancelButton,
                  icon: Icons.close,
                  tone: HanioTone.neutral,
                  onPressed: s.busy ? null : () => _cancel(cubit)),
            ]),
          if (s.draft)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: s.busy || sum.counted == 0
                    ? null
                    : () => _complete(cubit, s),
                icon: s.busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.task_alt),
                label: Text(l10n.stockCountCompleteButton),
              ),
            ),
        ]),
      ),
    );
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
  void didUpdateWidget(covariant _CountRow old) {
    super.didUpdateWidget(old);
    // Okutmayla sayilan disaridan degisirse alani guncelle.
    final v = widget.line['counted'];
    final cur =
        _c.text.trim().isEmpty ? null : parseNum(unformatInput(_c.text));
    if (v is num && v.toDouble() != cur) _c.text = numToInput(v);
  }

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
    final l10n = context.l10n;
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
                  style: context.type.bodySm.copyWith(
                      fontWeight: FontWeight.w800, color: p.onSurface)),
              const SizedBox(height: 3),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if ('${l['product_sku'] ?? ''}'.isNotEmpty)
                  Text('${l['product_sku']}', style: context.type.caption),
                if (lot.isNotEmpty)
                  LotChip(label: l10n.stockLotLabel(lot), expiry: exp)
                else if (tracked)
                  HanioChip(l10n.stockLotless, tone: HanioTone.neutral),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(l10n.stockCountExpected,
                style:
                    context.type.micro.copyWith(fontWeight: FontWeight.w400)),
            Text(qty(l['expected']),
                style: context.type.body
                    .copyWith(fontWeight: FontWeight.w800, color: p.ink2)),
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
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
              ],
              onChanged: (v) => widget.onChanged(
                  v.trim().isEmpty ? null : parseNum(unformatInput(v)), reason),
              decoration: InputDecoration(
                  isDense: true, hintText: l10n.stockCountCountedHint),
            ),
          ),
        ]),
        if (diff != null && diff != 0) ...[
          const SizedBox(height: 6),
          Row(children: [
            HanioChip(
                l10n.stockCountDiffChip('${diff > 0 ? '+' : ''}${qty(diff)}'),
                tone: diff < 0 ? HanioTone.danger : HanioTone.amber),
            const Spacer(),
            if (widget.editable)
              DropdownButton<String>(
                value: reason,
                hint: Text(l10n.stockCountReasonHint),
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
                  style: context.type.label
                      .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
          ]),
        ],
      ]),
    );
  }
}
