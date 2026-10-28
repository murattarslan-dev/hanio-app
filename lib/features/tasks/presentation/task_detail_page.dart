import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../../core/widgets/private_image.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/task.dart';
import '../data/task_repository.dart';
import '../logic/task_detail_cubit.dart';
import '../tasks_module.dart';

class TaskDetailPage extends StatelessWidget {
  const TaskDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TaskDetailCubit(TaskRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<TaskDetailCubit>().load(),
        child: _DetailView(id: id),
      ),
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
    final file =
        await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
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
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu görev kalıcı olarak silinecek.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    final err = await context.read<TaskDetailCubit>().remove();
    if (!mounted) return;
    if (err == null) {
      context.goTasks();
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
                IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(state.task)),
                IconButton(
                    icon: const Icon(Icons.delete_outline), onPressed: _delete),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          TaskDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          TaskDetailStatus.error => Center(child: Text(state.error ?? 'Hata')),
          TaskDetailStatus.loaded => _content(context, state),
        };
        if (isWide(context)) {
          final p = context.palette;
          return Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(bottom: BorderSide(color: p.line))),
              child: Row(children: [
                IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.goTasks()),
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
          body: Column(children: [
            PageActionBar(actions: actions),
            Expanded(child: body)
          ]),
        );
      },
    );
  }

  Widget _content(BuildContext context, TaskDetailState state) {
    final p = context.palette;
    final wide = isWide(context);
    final task = state.task;
    final requiresMedia = task['requires_media_on_complete'] == true;
    final status = (task['status'] ?? 'todo').toString();
    final priority = (task['priority'] ?? 'normal').toString();
    final due = parseTaskDue(task['due_date']);

    // --- Başlık kartı -------------------------------------------------------
    final head = Container(
      decoration: _cardDeco(p, 18),
      padding: const EdgeInsets.all(18),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              (task['title'] ?? '').toString(),
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface,
                  height: 1.25),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              _statusChip(p, status),
              if (requiresMedia)
                _chip(p, 'Medya zorunlu', p.accentBg, p.accentInk),
            ]),
          ]),
        ),
        const SizedBox(width: 12),
        _prioChip(p, priority),
      ]),
    );

    // --- Durum kartı --------------------------------------------------------
    final statusCard = Container(
      decoration: _cardDeco(p, 16),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionLabel(p, 'Durum'),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'todo', label: Text('Yapılacak')),
              ButtonSegment(value: 'in_progress', label: Text('Devam')),
              ButtonSegment(value: 'done', label: Text('Tamam')),
            ],
            selected: {status},
            onSelectionChanged: (sel) => _changeStatus(sel.first),
          ),
        ),
      ]),
    );

    // --- Bilgi satırları kartı ---------------------------------------------
    final infoCard = Container(
      decoration: _cardDeco(p, 16),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: [
        _infoRow(p, 'Bitiş', due == null ? 'Belirtilmedi' : formatTaskDue(due),
            valueColor: isTaskOverdue(due, status) ? p.danger : null),
        _infoRow(p, 'Öncelik', taskPriorityLabels[priority] ?? priority,
            last: true),
      ]),
    );

    // --- Açıklama kartı -----------------------------------------------------
    final desc = (task['description'] ?? '').toString();
    final descCard = desc.isEmpty
        ? null
        : Container(
            decoration: _cardDeco(p, 16),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _sectionLabel(p, 'Açıklama'),
              const SizedBox(height: 8),
              Text(desc,
                  style: TextStyle(fontSize: 13.5, color: p.ink2, height: 1.6)),
            ]),
          );

    // --- Medya kartı --------------------------------------------------------
    final mediaCard = Container(
      decoration: _cardDeco(p, 16),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionLabel(p, 'Medya'),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _pickMedia,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: p.line2, width: 2),
            ),
            child: Column(children: [
              Icon(Icons.cloud_upload_outlined, size: 22, color: p.ink3),
              const SizedBox(height: 5),
              Text('Fotoğraf / belge ekle',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.onSurface)),
            ]),
          ),
        ),
        if (state.attachments.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in state.attachments)
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: PrivateImage(
                  (a['url'] ?? '').toString(),
                  width: 88,
                  height: 88,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 88,
                    height: 88,
                    color: p.surfaceAlt,
                    child: Icon(Icons.broken_image_outlined, color: p.ink3),
                  ),
                ),
              ),
          ]),
        ],
      ]),
    );

    // --- Yorumlar kartı -----------------------------------------------------
    final commentsCard = Container(
      decoration: _cardDeco(p, 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionLabel(p, 'Yorumlar'),
        const SizedBox(height: 4),
        for (final c in state.comments)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.line))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                    color: p.primaryTint,
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.chat_bubble_outline,
                    size: 16, color: p.primaryInk),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text((c['body'] ?? '').toString(),
                    style: TextStyle(fontSize: 13, color: p.ink2, height: 1.5)),
              ),
            ]),
          ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _comment,
              decoration:
                  const InputDecoration(isDense: true, hintText: 'Yorum yaz…'),
              onSubmitted: (_) => _sendComment(),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: p.primary,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: _sendComment,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                child: Icon(Icons.send, size: 18, color: p.onPrimary),
              ),
            ),
          ),
        ]),
      ]),
    );

    // --- Yerleşim -----------------------------------------------------------
    final mainCol = <Widget>[];
    if (descCard != null) {
      mainCol.addAll([descCard, const SizedBox(height: 12)]);
    }
    mainCol.addAll([mediaCard, const SizedBox(height: 12), commentsCard]);

    if (wide) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(children: [
                head,
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(children: mainCol)),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 300,
                    child: Column(children: [
                      statusCard,
                      const SizedBox(height: 12),
                      infoCard,
                    ]),
                  ),
                ]),
              ]),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
      children: [
        head,
        const SizedBox(height: 12),
        statusCard,
        const SizedBox(height: 12),
        infoCard,
        const SizedBox(height: 12),
        ...mainCol,
      ],
    );
  }

  BoxDecoration _cardDeco(AppPalette p, double radius) => BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      );

  Widget _sectionLabel(AppPalette p, String t) => Text(
        t.toUpperCase(),
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: p.ink3),
      );

  Widget _infoRow(AppPalette p, String label, String value,
          {bool last = false, Color? valueColor}) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: p.line)),
        ),
        child: Row(children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: p.ink3)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? p.onSurface),
            ),
          ),
        ]),
      );

  Widget _chip(AppPalette p, String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(t,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
      );

  Widget _statusChip(AppPalette p, String status) {
    final label = taskStatusLabels[status] ?? status;
    switch (status) {
      case 'done':
        return _chip(p, label, p.primaryTint, p.primaryInk);
      case 'in_progress':
        return _chip(p, label, p.accentBg, p.accentInk);
      default:
        return _chip(p, label, p.surfaceAlt, p.ink2);
    }
  }

  Widget _prioChip(AppPalette p, String priority) {
    final label = taskPriorityLabels[priority] ?? priority;
    switch (priority) {
      case 'high':
        return _chip(p, label, p.dangerBg, p.danger);
      case 'low':
        return _chip(p, label, p.surfaceAlt, p.ink2);
      default:
        return _chip(p, label, p.primaryTint, p.primaryInk);
    }
  }
}
