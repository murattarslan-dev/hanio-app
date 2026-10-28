import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../data/survey_repository.dart';

/// Ziyaret detayinda anket bolumu. Sorulari + mevcut cevaplari yukler,
/// [editable] ise duzenlemeye + kaydetmeye izin verir.
class VisitSurveySection extends StatefulWidget {
  const VisitSurveySection(
      {super.key, required this.visitId, this.editable = true});

  final String visitId;
  final bool editable;

  @override
  State<VisitSurveySection> createState() => _VisitSurveySectionState();
}

class _VisitSurveySectionState extends State<VisitSurveySection> {
  final _repo = SurveyRepository();
  List<Map<String, dynamic>> _questions = const [];
  final _values = <String, String?>{};
  bool _loading = true;
  bool _saving = false;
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
      final qs = await _repo.questions();
      final ans = await _repo.answers(widget.visitId);
      _values.clear();
      _values.addAll(ans);
      if (!mounted) return;
      setState(() {
        _questions = qs;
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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _repo.saveAnswers(widget.visitId, _values);
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Anket kaydedildi')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Text(_error!, style: const TextStyle(color: Colors.red));
    }
    if (_questions.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Text('Anket', style: Theme.of(context).textTheme.titleSmall),
          const Spacer(),
          if (widget.editable)
            (_saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : TextButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Kaydet'),
                  )),
        ]),
        const SizedBox(height: 4),
        for (final q in _questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text((q['text'] ?? '').toString())),
                  if (q['required'] == true)
                    Text('*', style: TextStyle(color: scheme.error)),
                ]),
                const SizedBox(height: 4),
                _input(q),
              ],
            ),
          ),
      ],
    );
  }

  Widget _input(Map<String, dynamic> q) {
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
                visualDensity: VisualDensity.compact,
                onPressed: ro ? null : () => setState(() => _values[id] = '$i'),
                icon: Icon(i <= current ? Icons.star : Icons.star_border,
                    color: const Color(0xFFD97706)),
              ),
          ],
        );
      case 'boolean':
        return SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'true', label: Text('Evet')),
            ButtonSegment(value: 'false', label: Text('Hayir')),
          ],
          selected: (val == 'true' || val == 'false') ? {val!} : <String>{},
          emptySelectionAllowed: true,
          onSelectionChanged: ro
              ? null
              : (s) => setState(() => _values[id] = s.isEmpty ? null : s.first),
        );
      case 'select':
        final opts = (q['options'] ?? '')
            .toString()
            .split('\n')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        return DropdownButtonFormField<String>(
          initialValue: opts.contains(val) ? val : null,
          isExpanded: true,
          decoration: const InputDecoration(
              isDense: true, border: OutlineInputBorder()),
          items: [
            for (final o in opts) DropdownMenuItem(value: o, child: Text(o))
          ],
          onChanged: ro ? null : (v) => setState(() => _values[id] = v),
        );
      default: // text
        return TextFormField(
          initialValue: val,
          readOnly: ro,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
              isDense: true, border: OutlineInputBorder()),
          onChanged: (v) => _values[id] = v,
        );
    }
  }
}
