import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/payment_repository.dart';
import '../../logic/collection_rules.dart';
import '../../../../l10n/l10n.dart';

/// Carinin tahsilat takibi paneli: gecmis (not / soz) + yeni kayit formu.
/// Donus: bir sey kaydedildiyse true (liste yenilenir).
Future<bool?> showCollectionNotesSheet(
  BuildContext context, {
  required PaymentRepository repo,
  required String customerId,
  required String customerName,
  bool startWithForm = false,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    // Kok navigator: kabugun yuzen hub'inin USTUNDE acilsin.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
      heightFactor: .9,
      child: CollectionNotesSheet(
        repo: repo,
        customerId: customerId,
        customerName: customerName,
        startWithForm: startWithForm,
      ),
    ),
  );
}

class CollectionNotesSheet extends StatefulWidget {
  const CollectionNotesSheet({
    super.key,
    required this.repo,
    required this.customerId,
    required this.customerName,
    this.startWithForm = false,
  });

  final PaymentRepository repo;
  final String customerId;
  final String customerName;
  final bool startWithForm;

  @override
  State<CollectionNotesSheet> createState() => _CollectionNotesSheetState();
}

class _CollectionNotesSheetState extends State<CollectionNotesSheet> {
  List<Map<String, dynamic>> _notes = [];
  bool _loading = true;
  String? _error;
  bool _changed = false;
  bool _saving = false;

  /// Durumu degistirilen kayit (dugmeleri kilitler).
  String? _busyId;

  /// Panelin kendi SnackBar alani: sayfanin SnackBar'i panelin arkasinda kalir.
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  String _kind = 'promise';
  DateTime? _date;
  final _noteC = TextEditingController();
  final _amountC = TextEditingController();
  String? _formError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteC.dispose();
    _amountC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final n = await widget.repo.collectionNotes(widget.customerId);
      if (!mounted) return;
      setState(() {
        _notes = n;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    final note = _noteC.text.trim();
    String? err;
    double? amount;
    if (_kind == 'promise') {
      amount = parseNum(_amountC.text);
      err = validatePromise(_date, amount, DateTime.now());
    } else if (note.isEmpty) {
      err = context.l10n.paymentsNoteRequired;
    }
    setState(() => _formError = err);
    if (err != null) return;
    setState(() => _saving = true);
    try {
      await widget.repo.createCollectionNote({
        'customer_id': widget.customerId,
        'kind': _kind,
        if (note.isNotEmpty) 'note': note,
        if (_kind == 'promise') ...{
          'promise_date': _iso(_date!),
          'promise_amount': amount,
        },
      });
      if (!mounted) return;
      _noteC.clear();
      _amountC.clear();
      setState(() {
        _date = null;
        _saving = false;
        _changed = true;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = apiErrorMessage(e);
      });
    }
  }

  /// Soz/not kapatma: onay sorulmaz, hemen islenir; SnackBar'daki "Geri al"
  /// kaydi yeniden acar (PATCH status=open). Istek surerken satir kilitli.
  Future<void> _setStatus(Map<String, dynamic> n, String status) async {
    if (_busyId != null) return;
    final id = '${n['id']}';
    setState(() => _busyId = id);
    try {
      await widget.repo.updateCollectionNote(id, status);
      _changed = true;
      await _load();
      if (!mounted) return;
      _messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(noteClosedMessage('${n['kind']}', status)),
          action: SnackBarAction(
              label: context.l10n.commonUndo, onPressed: () => _reopen(id)),
        ));
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// "Geri al": kapatilan kaydi yeniden acar.
  Future<void> _reopen(String id) async {
    if (!mounted || _busyId != null) return;
    setState(() => _busyId = id);
    try {
      await widget.repo.updateCollectionNote(id, 'open');
      _changed = true;
      await _load();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: ScaffoldMessenger(
        key: _messenger,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          resizeToAvoidBottomInset: false,
          body: _list(p),
        ),
      ),
    );
  }

  Widget _list(AppPalette p) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, 24 + MediaQuery.viewInsetsOf(context).bottom),
      children: [
        Text(widget.customerName, style: context.type.subtitle),
        const SizedBox(height: 2),
        Text(context.l10n.paymentsCollectionsTitle,
            style: TextStyle(color: p.ink3)),
        const SizedBox(height: 14),
        _form(p),
        const SizedBox(height: 18),
        HanioSectionLabel(context.l10n.paymentsNotesHistory),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()))
        else if (_error != null)
          HanioError(message: _error, onRetry: _load)
        else if (_notes.isEmpty)
          Text(context.l10n.paymentsNotesEmpty, style: TextStyle(color: p.ink3))
        else
          for (final n in _notes) _noteTile(p, n),
      ],
    );
  }

  Widget _form(AppPalette p) {
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SegmentedButton<String>(
          segments: [
            ButtonSegment(
                value: 'promise',
                label: Text(context.l10n.paymentsNoteKindPromise)),
            ButtonSegment(
                value: 'note', label: Text(context.l10n.paymentsNoteKindNote)),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() {
            _kind = s.first;
            _formError = null;
          }),
        ),
        const SizedBox(height: 12),
        if (_kind == 'promise') ...[
          Row(children: [
            Expanded(
              child: HanioField(
                label: context.l10n.paymentsPromiseDate,
                child: OutlinedButton.icon(
                  key: const ValueKey('promise-date'),
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event, size: 18),
                  label: Text(_date == null
                      ? context.l10n.paymentsPickDate
                      : dayText(_date)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: HanioField(
                label: context.l10n.paymentsAmountTryLabel,
                child: TextField(
                  key: const ValueKey('promise-amount'),
                  controller: _amountC,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(isDense: true),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 10),
        ],
        HanioField(
          label: _kind == 'promise'
              ? context.l10n.paymentsNoteOptionalLabel
              : context.l10n.paymentsNoteKindNote,
          child: TextField(
            key: const ValueKey('collection-note'),
            controller: _noteC,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(
                isDense: true, hintText: context.l10n.paymentsNoteHint),
          ),
        ),
        if (_formError != null) ...[
          const SizedBox(height: 8),
          Text(_formError!,
              style: context.type.bodySm.copyWith(color: p.danger)),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check, size: 18),
            label: Text(_kind == 'promise'
                ? context.l10n.paymentsPromiseSave
                : context.l10n.paymentsNoteSave),
          ),
        ),
      ]),
    );
  }

  Widget _noteTile(AppPalette p, Map<String, dynamic> n) {
    final promise = n['kind'] == 'promise';
    final state = (n['state'] ?? n['status'] ?? '').toString();
    final open = n['status'] == 'open';
    final tone = switch (state) {
      'late' || 'broken' => HanioTone.danger,
      'kept' => HanioTone.teal,
      'due_today' => HanioTone.amber,
      _ => HanioTone.neutral,
    };
    final at = dayText(n['created_at']);
    final user = (n['user_name'] ?? '').toString();
    final note = (n['note'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HanioCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(promise ? Icons.handshake_outlined : Icons.notes,
                size: 18, color: p.ink3),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  promise ? promiseText(n) : context.l10n.paymentsNoteKindNote,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: p.onSurface)),
            ),
            if (promise || state == 'cancelled')
              HanioChip(promiseStateLabels[state] ?? state, tone: tone),
          ]),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(note, style: TextStyle(color: p.ink2)),
          ],
          const SizedBox(height: 4),
          Text([at, if (user.isNotEmpty) user].join(' · '),
              style: context.type.caption),
          if (open) ...[
            const SizedBox(height: 6),
            if (_busyId == '${n['id']}')
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(minHeight: 2),
              )
            else
              Wrap(spacing: 8, children: [
                if (promise) ...[
                  TextButton(
                      onPressed:
                          _busyId != null ? null : () => _setStatus(n, 'kept'),
                      child: Text(context.l10n.paymentsPromiseKept)),
                  TextButton(
                      onPressed: _busyId != null
                          ? null
                          : () => _setStatus(n, 'broken'),
                      child: Text(context.l10n.paymentsPromiseBroken)),
                ],
                TextButton(
                    style: TextButton.styleFrom(foregroundColor: p.danger),
                    onPressed: _busyId != null
                        ? null
                        : () => _setStatus(n, 'cancelled'),
                    child: Text(context.l10n.paymentsPromiseWithdraw)),
              ]),
          ],
        ]),
      ),
    );
  }
}
