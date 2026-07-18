import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/task.dart';
import '../data/task_repository.dart';
import '../logic/task_detail_cubit.dart';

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
    if (err != null && mounted) _snack(err); // orn: medya zorunlu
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
    await openCrudForm(
      context,
      config: cfg,
      initial: task,
      onSave: (b) async {
        try {
          await repo.update(widget.id, b);
          return null;
        } catch (e) {
          return apiErrorMessage(e);
        }
      },
    );
    if (mounted) context.read<TaskDetailCubit>().load();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu gorev kalici olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgec')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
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
        return Scaffold(
          appBar: AppBar(
            title: const Text('Gorev'),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/m/tasks')),
            actions: loaded
                ? [
                    IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(state.task)),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
                  ]
                : null,
          ),
          body: switch (state.status) {
            TaskDetailStatus.loading => const Center(child: CircularProgressIndicator()),
            TaskDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
            TaskDetailStatus.loaded => _body(context, state),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, TaskDetailState state) {
    final task = state.task;
    final requiresMedia = task['requires_media_on_complete'] == true;
    final status = (task['status'] ?? 'todo').toString();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text((task['title'] ?? '').toString(),
            style: Theme.of(context).textTheme.titleLarge),
        if ((task['description'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(task['description'].toString()),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          Chip(label: Text('Oncelik: ${taskPriorityLabels[task['priority']] ?? task['priority']}')),
          if (requiresMedia)
            const Chip(
              avatar: Icon(Icons.photo_camera_outlined, size: 18),
              label: Text('Tamamlamak icin medya zorunlu'),
            ),
        ]),
        const SizedBox(height: 20),
        Text('Durum', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'todo', label: Text('Yapilacak')),
            ButtonSegment(value: 'in_progress', label: Text('Devam')),
            ButtonSegment(value: 'done', label: Text('Tamam')),
          ],
          selected: {status},
          onSelectionChanged: (sel) => _changeStatus(sel.first),
        ),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
            child: Text('Medya (${state.attachments.length})',
                style: Theme.of(context).textTheme.titleSmall),
          ),
          TextButton.icon(
              onPressed: _pickMedia, icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Ekle')),
        ]),
        const SizedBox(height: 8),
        if (state.attachments.isEmpty)
          Text('Medya yok', style: TextStyle(color: Theme.of(context).colorScheme.outline))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in state.attachments)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    (a['url'] ?? '').toString(),
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 88,
                      height: 88,
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 24),
        Text('Yorumlar (${state.comments.length})',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final c in state.comments)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.chat_bubble_outline, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text((c['body'] ?? '').toString())),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _comment,
              decoration: const InputDecoration(isDense: true, hintText: 'Yorum ekle...'),
              onSubmitted: (_) => _sendComment(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _sendComment, icon: const Icon(Icons.send)),
        ]),
        const SizedBox(height: 24),
      ],
    );
  }
}
