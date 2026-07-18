import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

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
      child: const _View(),
    );
  }
}

class _View extends StatelessWidget {
  const _View();

  Future<void> _openForm(BuildContext context, {Map<String, dynamic>? item}) async {
    final cubit = context.read<SurveyQuestionsCubit>();
    await showDialog<void>(
      context: context,
      builder: (_) => _QuestionForm(cubit: cubit, item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anket Sorulari'),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/visits')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(context),
        child: const Icon(Icons.add),
      ),
      body: BlocBuilder<SurveyQuestionsCubit, SurveyQState>(
        builder: (context, state) {
          switch (state.status) {
            case SurveyQStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case SurveyQStatus.error:
              return Center(child: Text(state.error ?? 'Hata'));
            case SurveyQStatus.loaded:
              if (state.items.isEmpty) {
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('Henuz soru yok', style: TextStyle(color: scheme.outline)),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () => _openForm(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Soru ekle'),
                    ),
                  ]),
                );
              }
              return ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final q = state.items[i];
                  final active = q['is_active'] != false;
                  return ListTile(
                    leading: CircleAvatar(child: Text('${q['sort_order'] ?? 0}')),
                    title: Text((q['text'] ?? '').toString(),
                        style: TextStyle(color: active ? null : scheme.outline)),
                    subtitle: Text([
                      surveyTypeLabels[(q['type'] ?? '').toString()] ?? q['type'],
                      if (q['required'] == true) 'Zorunlu',
                      if (!active) 'Pasif',
                    ].where((e) => (e ?? '').toString().isNotEmpty).join('  ·  ')),
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onTap: () => _openForm(context, item: q),
                  );
                },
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Soru metni gir')));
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
    final err = await widget.cubit.save(body, id: widget.item?['id']?.toString());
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
        content: const Text('Bu soru silinecek. (Pasife almak icin duzenleyip kapatabilirsin.)'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
                value: _type,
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
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            label: const Text('Sil', style: TextStyle(color: Colors.red)),
          ),
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Kapat')),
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
