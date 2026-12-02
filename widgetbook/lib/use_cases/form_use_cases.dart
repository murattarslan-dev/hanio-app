import 'package:material_ui/material_ui.dart';
import 'package:hanio_app/core/utils/form_values.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'package:hanio_app/core/widgets/unsaved_changes_guard.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/sample.dart';

/// Form korumalari (`unsaved_changes_guard.dart`).
List<WidgetbookNode> formComponents() => [
  WidgetbookComponent(
    name: 'UnsavedChangesGuard',
    useCases: [
      WidgetbookUseCase(
        name: 'Kirli form',
        builder: (context) => CatalogPage(
          note:
              'Formu aç, bir alanı değiştir, sonra "Vazgeç" ya da geri '
              'oka bas: onay sorulur. Kaydet onaysız çıkar.',
          children: [
            HanioButton(
              'Ziyaret notu formunu aç',
              icon: Icons.edit_note,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const _GuardedFormPage(),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
];

class _GuardedFormPage extends StatefulWidget {
  const _GuardedFormPage();

  @override
  State<_GuardedFormPage> createState() => _GuardedFormPageState();
}

class _GuardedFormPageState extends State<_GuardedFormPage> {
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController(text: 'Implant seti tanıtımı');
  final _note = TextEditingController();
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _subject.dispose();
    _note.dispose();
    super.dispose();
  }

  void _changed(String _) {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _dirty = false;
    });
    await UnsavedChangesGuard.leave(context, force: true);
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      dirty: _dirty,
      child: Scaffold(
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  // Katalogda kabuk yok: kabugun geri okunun yaptigi gibi maybePop.
                  IconButton(
                    tooltip: 'Geri',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Ziyaret notu',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (_dirty)
                    const HanioChip('Kaydedilmedi', tone: HanioTone.amber),
                ],
              ),
              const SizedBox(height: 12),
              HanioField(
                label: 'Konu',
                child: TextFormField(
                  controller: _subject,
                  textInputAction: TextInputAction.next,
                  onChanged: _changed,
                  validator: requiredText,
                ),
              ),
              const SizedBox(height: 12),
              HanioField(
                label: 'Not',
                child: TextFormField(
                  controller: _note,
                  minLines: 3,
                  maxLines: 6,
                  textInputAction: TextInputAction.newline,
                  onChanged: _changed,
                  decoration: const InputDecoration(
                    hintText: 'Görüşmede konuşulanlar, sonraki adım…',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: HanioButton(
                      'Vazgeç',
                      tone: HanioTone.neutral,
                      expand: true,
                      onPressed: () => UnsavedChangesGuard.leave(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HanioButton(
                      'Kaydet',
                      icon: Icons.check,
                      expand: true,
                      loading: _saving,
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
