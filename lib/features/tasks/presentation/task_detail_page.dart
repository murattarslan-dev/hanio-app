import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/task.dart';
import '../data/task_repository.dart';
import '../logic/task_detail_cubit.dart';

const _red = Color(0xFFDC2626);
const _statusColors = {
  'todo': Color(0xFF9CA3AF),
  'in_progress': Color(0xFF2563EB),
  'done': Color(0xFF059669),
};
const _priorityColors = {
  'low': Color(0xFF6B7B75),
  'normal': Color(0xFF2563EB),
  'high': Color(0xFFDC2626),
};

class TaskDetailPage extends StatelessWidget {
  const TaskDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TaskDetailCubit(TaskRepository(), id),
      child: _DetailView(id: id),
    );
  }
}

class _DetailView extends StatefulWidget {
  const _DetailView({required this.id});
  final String id;
  @override
  State<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<_DetailView> {
  final _comment = TextEditingController();
  final _picker = ImagePicker();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _changeStatus(String s) async {
    final err = await context.read<TaskDetailCubit>().changeStatus(s);
    if (err != null && mounted) _snack(err);
  }

  Future<void> _pickMedia() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null || !mounted) return;
    final err = await context.read<TaskDetailCubit>().addMedia(file);
    if (err != null && mounted) _snack(err);
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    final err = await context.read<TaskDetailCubit>().addComment(text);
    if (!mounted) return;
    if (err == null) {
      _comment.clear();
    } else {
      _snack(err);
    }
  }

  Future<void> _edit(Map<String, dynamic> task) async {
    final cfg = moduleByKey('tasks')!;
    final repo = TaskRepository();
    await openCrudForm(context, config: cfg, initial: task, onSave: (b) async {
      try {
        await repo.update(widget.id, b);
        return null;
      } catch (e) {
        return apiErrorMessage(e);
      }
    });
    if (mounted) context.read<TaskDetailCubit>().load();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu görev kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await context.read<TaskDetailCubit>().remove();
    if (!mounted) return;
    if (err == null) {
      context.go('/m/tasks');
    } else {
      _snack(err);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TaskDetailCubit, TaskDetailState>(
      builder: (context, state) {
        final loaded = state.status == TaskDetailStatus.loaded;
        final actions = loaded
            ? [
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(state.task)),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          TaskDetailStatus.loading => const Center(child: CircularProgressIndicator()),
          TaskDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          TaskDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final scheme = Theme.of(context).colorScheme;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/tasks')),
                const SizedBox(width: 6),
                Text('Görev', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                ...actions,
              ]),
            ),
            Expanded(child: body),
          ]);
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Görev'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/tasks')), actions: actions),
          body: body,
        );
      },
    );
  }

  Widget _content(BuildContext context, TaskDetailState state) {
    final wide = isWide(context);
    final task = state.task;
    final requiresMedia = task['requires_media_on_complete'] == true;
    final status = (task['status'] ?? 'todo').toString();
    final priority = (task['priority'] ?? 'normal').toString();
    final sc = _statusColors[status] ?? Theme.of(context).colorScheme.outline;
    final pc = _priorityColors[priority] ?? Theme.of(context).colorScheme.outline;

    final head = Row(children: [
      Container(width: 12, height: 12, decoration: BoxDecoration(color: sc, shape: BoxShape.circle)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text((task['title'] ?? '').toString(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          _tag(taskStatusLabels[status] ?? status, sc),
          _tag(taskPriorityLabels[priority] ?? priority, pc),
          if (requiresMedia) _tag('Medya zorunlu', const Color(0xFFD97706)),
        ]),
      ])),
    ]);

    final descCard = (task['description'] ?? '').toString().isEmpty
        ? null
        : _card(context, title: 'Açıklama', child: Text(task['description'].toString(), style: const TextStyle(height: 1.5)));

    final statusCard = _card(context, title: 'Durum', child: SegmentedButton<String>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: 'todo', label: Text('Yapılacak')),
        ButtonSegment(value: 'in_progress', label: Text('Devam')),
        ButtonSegment(value: 'done', label: Text('Tamam')),
      ],
      selected: {status},
      onSelectionChanged: (sel) => _changeStatus(sel.first),
    ));

    final mediaCard = _card(context, title: 'Medya (${state.attachments.length})', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (state.attachments.isEmpty)
        Text('Medya yok', style: TextStyle(color: Theme.of(context).colorScheme.outline))
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in state.attachments)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network((a['url'] ?? '').toString(), width: 88, height: 88, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(width: 88, height: 88, color: Theme.of(context).colorScheme.surfaceContainerHighest, child: const Icon(Icons.broken_image_outlined))),
            ),
        ]),
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _pickMedia, icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: const Text('Ekle'))),
    ]));

    final commentsCard = _card(context, title: 'Yorumlar (${state.comments.length})', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final c in state.comments)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.chat_bubble_outline, size: 18, color: Theme.of(context).colorScheme.outline),
            const SizedBox(width: 10),
            Expanded(child: Text((c['body'] ?? '').toString())),
          ]),
        ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: TextField(controller: _comment, decoration: const InputDecoration(isDense: true, hintText: 'Yorum ekle...'), onSubmitted: (_) => _sendComment())),
        const SizedBox(width: 8),
        IconButton.filled(onPressed: _sendComment, icon: const Icon(Icons.send)),
      ]),
    ]));

    final mainCol = <Widget>[];
    if (descCard != null) mainCol.addAll([descCard, const SizedBox(height: 16)]);
    mainCol.addAll([mediaCard, const SizedBox(height: 16), commentsCard]);

    final children = <Widget>[head, const SizedBox(height: 16)];
    if (wide) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: mainCol)),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: statusCard),
      ]));
    } else {
      children.add(statusCard);
      children.add(const SizedBox(height: 16));
      children.addAll(mainCol);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 28),
      children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: children)))],
    );
  }

  Widget _card(BuildContext context, {required String title, required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }

  Widget _tag(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
      );
}
