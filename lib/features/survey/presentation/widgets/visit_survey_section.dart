import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../data/survey_repository.dart';
import '../../logic/survey_rules.dart';

/// Ziyaret detayinin anket bolumunu disaridan yonetir: cikis (check-out)
/// oncesi kaydedilmemis cevaplar kaydedilir, zorunlu sorular denetlenir.
class VisitSurveyController {
  _VisitSurveySectionState? _state;

  /// Sorular yuklendi ve en az bir soru var.
  bool get hasQuestions => _state?._questions.isNotEmpty ?? false;

  /// Kaydedilmemis cevap var.
  bool get dirty => _state?._dirty ?? false;

  /// Cevaplanmamis zorunlu sorular (yuklenmediyse bos). Hatalari alanlarda
  /// gosterir.
  List<String> missingRequired() => _state?._missing(show: true) ?? const [];

  /// Cevaplari kaydeder; hata metni doner (null = basarili ya da gerek yok).
  Future<String?> save() async => _state?._persist();
}

/// Ziyaret detayinda anket bolumu. Sorulari + mevcut cevaplari yukler,
/// [editable] ise duzenlemeye + kaydetmeye izin verir. Soru yoksa hicbir sey
/// cizmez; varsa [frame] ile (orn. kart) sarilir.
class VisitSurveySection extends StatefulWidget {
  const VisitSurveySection(
      {super.key,
      required this.visitId,
      this.editable = true,
      this.controller,
      this.frame});

  final String visitId;
  final bool editable;
  final VisitSurveyController? controller;
  final Widget Function(Widget child)? frame;

  @override
  State<VisitSurveySection> createState() => _VisitSurveySectionState();
}

class _VisitSurveySectionState extends State<VisitSurveySection> {
  final _repo = SurveyRepository();
  List<Map<String, dynamic>> _questions = const [];
  final _values = <String, String?>{};
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  bool _showErrors = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _load();
  }

  @override
  void didUpdateWidget(VisitSurveySection old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller?._state == this) old.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r =
          await Future.wait([_repo.questions(), _repo.answers(widget.visitId)]);
      if (!mounted) return;
      setState(() {
        _questions = r[0] as List<Map<String, dynamic>>;
        _values
          ..clear()
          ..addAll(r[1] as Map<String, String>);
        _dirty = false;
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

  void _set(String id, String? v) => setState(() {
        _values[id] = v;
        _dirty = true;
      });

  List<String> _missing({bool show = false}) {
    final m = missingRequiredAnswers(_questions, _values);
    if (show && m.isNotEmpty && mounted) setState(() => _showErrors = true);
    return m;
  }

  Future<String?> _persist() async {
    if (!_dirty) return null;
    setState(() => _saving = true);
    try {
      await _repo.saveAnswers(widget.visitId, _values);
      if (mounted) {
        setState(() {
          _saving = false;
          _dirty = false;
        });
      }
      return null;
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      return apiErrorMessage(e);
    }
  }

  Future<void> _save() async {
    if (_missing(show: true).isNotEmpty) {
      _snack(context.l10n.surveyAnswerRequiredSnack);
      return;
    }
    final err = await _persist();
    if (mounted) _snack(err ?? context.l10n.surveyAnswersSaved);
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Widget _framed(Widget child) => widget.frame?.call(child) ?? child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      return _framed(const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      ));
    }
    if (_error != null) {
      return _framed(HanioError(message: _error, onRetry: _load));
    }
    if (_questions.isEmpty) return const SizedBox.shrink();

    final missing =
        _showErrors ? missingRequiredAnswers(_questions, _values) : const [];
    return _framed(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.editable)
          Row(children: [
            Expanded(
              child: Text(
                  _dirty
                      ? context.l10n.surveyAnswersUnsaved
                      : context.l10n.surveyAnswersSavedState,
                  style: context.type.label.copyWith(
                      color: _dirty ? p.accentInk : p.ink3,
                      fontWeight: FontWeight.w400)),
            ),
            TextButton.icon(
              onPressed: _saving || !_dirty ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_outlined, size: 18),
              label: Text(context.l10n.commonSave),
            ),
          ]),
        const SizedBox(height: 4),
        for (final q in _questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                      child: Text((q['text'] ?? '').toString(),
                          style: context.type.body)),
                  if (q['required'] == true)
                    Text(' *', style: TextStyle(color: p.danger)),
                ]),
                const SizedBox(height: 4),
                _input(q),
                if (missing.contains((q['id'] ?? '').toString()))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(context.l10n.surveyAnswerRequired,
                        style: context.type.caption.copyWith(color: p.danger)),
                  ),
              ],
            ),
          ),
      ],
    ));
  }

  Widget _input(Map<String, dynamic> q) {
    final p = context.palette;
    final id = (q['id'] ?? '').toString();
    final type = (q['type'] ?? 'text').toString();
    final val = _values[id];
    final ro = !widget.editable;

    switch (type) {
      case 'rating':
        final current = int.tryParse(val ?? '') ?? 0;
        return Row(
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                tooltip: context.l10n.surveyRatingTooltip(i),
                onPressed: ro ? null : () => _set(id, '$i'),
                icon: Icon(i <= current ? Icons.star : Icons.star_border,
                    color: p.accent),
              ),
          ],
        );
      case 'boolean':
        return SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'true', label: Text(context.l10n.surveyYes)),
            ButtonSegment(value: 'false', label: Text(context.l10n.surveyNo)),
          ],
          selected: (val == 'true' || val == 'false') ? {val!} : <String>{},
          emptySelectionAllowed: true,
          onSelectionChanged:
              ro ? null : (s) => _set(id, s.isEmpty ? null : s.first),
        );
      case 'select':
        final opts = surveyOptions(q['options']);
        return DropdownButtonFormField<String>(
          initialValue: opts.contains(val) ? val : null,
          isExpanded: true,
          decoration: InputDecoration(
              isDense: true, hintText: context.l10n.surveySelectHint),
          items: [
            for (final o in opts) DropdownMenuItem(value: o, child: Text(o))
          ],
          onChanged: ro ? null : (v) => _set(id, v),
        );
      default: // text
        return TextFormField(
          initialValue: val,
          readOnly: ro,
          minLines: 1,
          maxLines: 3,
          maxLength: 1000,
          decoration: const InputDecoration(isDense: true, counterText: ''),
          onChanged: (v) {
            _values[id] = v;
            if (!_dirty) setState(() => _dirty = true);
          },
        );
    }
  }
}
