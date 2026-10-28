import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../data/survey_repository.dart';
import '../logic/survey_questions_cubit.dart';

const surveyTypeLabels = {
  'text': 'Metin',
  'rating': 'Puan (1-5)',
  'boolean': 'Evet/Hayir',
  'select': 'Coktan secmeli',
};

class SurveyQuestionsPage extends StatelessWidget {
  const SurveyQuestionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SurveyQuestionsCubit(SurveyRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<SurveyQuestionsCubit>().load(),
        child: const _View(),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View();

  Future<void> _openForm(BuildContext context,
      {Map<String, dynamic>? item}) async {
    final cubit = context.read<SurveyQuestionsCubit>();
    await showDialog<void>(
      context: context,
      builder: (_) => _QuestionForm(cubit: cubit, item: item),
    );
  }

  Widget _typeChip(BuildContext context, String label, {Color? bg, Color? fg}) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg ?? p.primaryTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: fg ?? p.primaryInk,
        ),
      ),
    );
  }

  Widget _questionCard(
      BuildContext context, Map<String, dynamic> q, int index) {
    final p = context.palette;
    final active = q['is_active'] != false;
    final type = (q['type'] ?? '').toString();
    final typeLabel = surveyTypeLabels[type] ?? (type.isEmpty ? 'Metin' : type);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openForm(context, item: q),
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '${q['sort_order'] ?? (index + 1)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: p.ink2,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (q['text'] ?? '').toString(),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        color: active ? p.onSurface : p.ink3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _typeChip(context, typeLabel),
                        if (q['required'] == true)
                          _typeChip(context, 'Zorunlu',
                              bg: p.accentBg, fg: p.accentInk),
                        if (!active)
                          _typeChip(context, 'Pasif',
                              bg: p.surfaceAlt, fg: p.ink2),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.edit_outlined, size: 18, color: p.ink3),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: BlocBuilder<SurveyQuestionsCubit, SurveyQState>(
        builder: (context, state) {
          switch (state.status) {
            case SurveyQStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case SurveyQStatus.error:
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline, size: 34, color: p.danger),
                      const SizedBox(height: 10),
                      Text(
                        state.error ?? 'Hata',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.ink2, fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
              );
            case SurveyQStatus.loaded:
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
                children: [
                  Text(
                    'Saha ziyaretlerinde sorulacak anket sorularini yonet.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: p.ink3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (state.items.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 28),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.line2),
                      ),
                      child: Text(
                        'Henuz soru eklenmedi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: p.ink3,
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < state.items.length; i++) ...[
                      _questionCard(context, state.items[i], i),
                      const SizedBox(height: 10),
                    ],
                  const SizedBox(height: 2),
                  Container(
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.line2),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _openForm(context),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Yeni anket sorusu ekle'),
                      ),
                    ),
                  ),
                ],
              );
          }
        },
      ),
    );
  }
}

class _QuestionForm extends StatefulWidget {
  const _QuestionForm({required this.cubit, this.item});
  final SurveyQuestionsCubit cubit;
  final Map<String, dynamic>? item;

  @override
  State<_QuestionForm> createState() => _QuestionFormState();
}

class _QuestionFormState extends State<_QuestionForm> {
  late final TextEditingController _text;
  late final TextEditingController _options;
  late final TextEditingController _sort;
  String _type = 'text';
  bool _required = false;
  bool _active = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _text = TextEditingController(text: (it?['text'] ?? '').toString());
    _options = TextEditingController(text: (it?['options'] ?? '').toString());
    _sort = TextEditingController(text: (it?['sort_order'] ?? 0).toString());
    _type = (it?['type'] ?? 'text').toString();
    _required = it?['required'] == true;
    _active = it?['is_active'] != false;
  }

  @override
  void dispose() {
    _text.dispose();
    _options.dispose();
    _sort.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Soru metni gir')));
      return;
    }
    final body = <String, dynamic>{
      'text': text,
      'type': _type,
      'options': _type == 'select' ? _options.text.trim() : null,
      'sort_order': int.tryParse(_sort.text.trim()) ?? 0,
      'required': _required,
      'is_active': _active,
    };
    setState(() => _submitting = true);
    final err =
        await widget.cubit.save(body, id: widget.item?['id']?.toString());
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err == null) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text(
            'Bu soru silinecek. (Pasife almak icin duzenleyip kapatabilirsin.)'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgec')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _submitting = true);
    final err = await widget.cubit.remove(widget.item!['id'].toString());
    if (!mounted) return;
    setState(() => _submitting = false);
    if (err == null) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Text(widget.item == null ? 'Yeni soru' : 'Soru duzenle'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _text,
                decoration: const InputDecoration(labelText: 'Soru metni'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Cevap tipi'),
                items: [
                  for (final e in surveyTypeLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'text'),
              ),
              if (_type == 'select') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _options,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Secenekler',
                    helperText: 'Her satira bir secenek',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _sort,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sira'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Zorunlu'),
                value: _required,
                onChanged: (v) => setState(() => _required = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktif'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.item != null)
          TextButton.icon(
            onPressed: _submitting ? null : _delete,
            icon: Icon(Icons.delete_outline, color: p.danger),
            label: Text('Sil', style: TextStyle(color: p.danger)),
          ),
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Kapat')),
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
