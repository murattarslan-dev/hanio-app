import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/network/file_links.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../../core/widgets/private_image.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/task.dart';
import '../data/task_repository.dart';
import '../logic/task_detail_cubit.dart';
import '../tasks_module.dart';
import '../../../l10n/l10n.dart';
import 'task_labels.dart';

class TaskDetailPage extends StatelessWidget {
  const TaskDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TaskDetailCubit(TaskRepository(), id),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<TaskDetailCubit>().load(silent: true),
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
  bool _statusBusy = false;
  bool _uploading = false;
  bool _sending = false;
  final Set<String> _deletingAttachments = {};

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _changeStatus(String s, TaskDetailState state) async {
    if (_statusBusy) return;
    final task = state.task;
    if (s == 'done' &&
        task['requires_media_on_complete'] == true &&
        state.attachments.isEmpty) {
      _snack(context.l10n.tasksDetailMediaRequired);
      return;
    }
    setState(() => _statusBusy = true);
    final err = await context.read<TaskDetailCubit>().changeStatus(s);
    if (!mounted) return;
    setState(() => _statusBusy = false);
    if (err != null) _snack(err);
  }

  Future<void> _pickMedia() async {
    if (_uploading) return;
    final file =
        await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    final err = await context.read<TaskDetailCubit>().addMedia(file);
    if (!mounted) return;
    setState(() => _uploading = false);
    _snack(err ?? context.l10n.tasksPhotoAdded);
  }

  Future<void> _deleteAttachment(Map<String, dynamic> a) async {
    final aid = (a['id'] ?? '').toString();
    if (aid.isEmpty || _deletingAttachments.contains(aid)) return;
    if (!await confirmAction(context,
        title: context.l10n.tasksAttachmentDeleteTitle,
        message: context.l10n.tasksAttachmentDeleteMessage,
        confirmLabel: context.l10n.tasksAttachmentDelete)) {
      return;
    }
    if (!mounted) return;
    setState(() => _deletingAttachments.add(aid));
    final err = await context.read<TaskDetailCubit>().removeAttachment(aid);
    if (!mounted) return;
    setState(() => _deletingAttachments.remove(aid));
    _snack(err ?? context.l10n.tasksAttachmentDeleted);
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final err = await context.read<TaskDetailCubit>().addComment(text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (err == null) {
      _comment.clear();
    } else {
      _snack(err);
    }
  }

  /// "Ayse Kaya · 28.10.2026 14:05" (yazar adi API'den `user_name`).
  String _commentMeta(Map<String, dynamic> c) => [
        (c['user_name'] ?? '').toString().trim(),
        dateTimeText(c['created_at']),
      ].where((e) => e.isNotEmpty).join(' · ');

  bool _canDeleteAttachment(BuildContext context, Map<String, dynamic> a) {
    final user = context.read<AuthCubit>().state.user;
    if (user == null) return false;
    return canDeleteTaskAttachment(a, userId: user.id, role: user.role);
  }

  /// Kucuk gorselin kosesinde 44 dp silme dugmesi (istek surerken kilitli).
  Widget _attachmentDeleteButton(AppPalette p, Map<String, dynamic> a) {
    final busy = _deletingAttachments.contains((a['id'] ?? '').toString());
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        tooltip: context.l10n.tasksAttachmentDelete,
        padding: EdgeInsets.zero,
        onPressed: busy ? null : () => _deleteAttachment(a),
        style: IconButton.styleFrom(
          backgroundColor: p.surface.withValues(alpha: 0.85),
          disabledBackgroundColor: p.surface.withValues(alpha: 0.85),
          minimumSize: const Size(44, 44),
        ),
        icon: busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(Icons.delete_outline, size: 18, color: p.danger),
      ),
    );
  }

  Future<void> _openAttachment(String url) async {
    if (url.isEmpty) return;
    final ok = await openFileUrl(url);
    if (!ok && mounted) _snack(context.l10n.tasksFileOpenError);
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
    if (mounted) context.read<TaskDetailCubit>().load(silent: true);
  }

  Future<void> _delete() async {
    final ok = await confirmAction(context,
        title: context.l10n.tasksDeleteConfirmTitle,
        message: context.l10n.tasksDeleteConfirmMessage,
        confirmLabel: context.l10n.tasksDelete);
    if (!ok || !mounted) return;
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
                    tooltip: context.l10n.tasksEdit,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(state.task)),
                IconButton(
                    tooltip: context.l10n.tasksDelete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _delete),
              ]
            : <Widget>[];
        final body = switch (state.status) {
          TaskDetailStatus.loading =>
            const Center(child: CircularProgressIndicator()),
          TaskDetailStatus.error => HanioError(
              message: state.error,
              onRetry: context.read<TaskDetailCubit>().load),
          TaskDetailStatus.loaded => _content(context, state),
        };
        final title = loaded ? (state.task['title'] ?? '').toString() : null;
        if (isWide(context)) {
          final p = context.palette;
          return ShellTitle(
              title: title,
              child: Column(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                      color: p.surface,
                      border: Border(bottom: BorderSide(color: p.line))),
                  child: Row(children: [
                    IconButton(
                        tooltip: context.l10n.tasksBack,
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => context.goTasks()),
                    const SizedBox(width: 6),
                    Text(context.l10n.tasksDetailTitle,
                        style: Theme.of(context).textTheme.titleLarge),
                    const Spacer(),
                    ...actions,
                  ]),
                ),
                Expanded(child: body),
              ]));
        }
        return ShellTitle(
          title: title,
          child: Scaffold(
            body: Column(children: [
              PageActionBar(actions: actions),
              Expanded(child: body)
            ]),
          ),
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
    final start = parseTaskDue(task['start_at']);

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
              style: context.type.subtitle.copyWith(height: 1.25),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              _statusChip(p, status),
              if (requiresMedia)
                _chip(p, context.l10n.tasksMediaRequiredChip, p.accentBg,
                    p.accentInk),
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
        _sectionLabel(p, context.l10n.tasksSectionStatus),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final s in taskStatuses)
                ButtonSegment(
                    value: s,
                    enabled: !_statusBusy,
                    label: Text(taskStatusLabel(context.l10n, s),
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            selected: {status},
            onSelectionChanged:
                _statusBusy ? null : (sel) => _changeStatus(sel.first, state),
          ),
        ),
        if (_statusBusy) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2),
        ],
        if (requiresMedia && state.attachments.isEmpty && status != 'done') ...[
          const SizedBox(height: 8),
          Text(context.l10n.tasksMediaRequiredHint,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.accentInk)),
        ],
      ]),
    );

    // --- Bilgi satırları kartı ---------------------------------------------
    final infoCard = Container(
      decoration: _cardDeco(p, 16),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: [
        if (start != null)
          _infoRow(p, context.l10n.tasksFieldStart, formatTaskDue(start)),
        _infoRow(p, context.l10n.tasksFieldDue,
            due == null ? context.l10n.tasksDueNotSet : formatTaskDue(due),
            valueColor: isTaskOverdue(due, status) ? p.danger : null),
        _infoRow(p, context.l10n.tasksFieldPriority,
            taskPriorityLabel(context.l10n, priority),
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
              _sectionLabel(p, context.l10n.tasksSectionDescription),
              const SizedBox(height: 8),
              Text(desc, style: context.type.bodySm.copyWith(height: 1.6)),
            ]),
          );

    // --- Medya kartı --------------------------------------------------------
    final mediaCard = Container(
      decoration: _cardDeco(p, 16),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionLabel(p, context.l10n.tasksSectionPhotos),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          enabled: !_uploading,
          child: Material(
            color: p.surfaceAlt,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: _uploading ? null : _pickMedia,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: p.line2, width: 2),
                ),
                child: Column(children: [
                  _uploading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.add_photo_alternate_outlined,
                          size: 22, color: p.ink3),
                  const SizedBox(height: 5),
                  Text(
                      _uploading
                          ? context.l10n.tasksUploading
                          : context.l10n.tasksAddPhoto,
                      style: context.type.bodySm.copyWith(
                          fontWeight: FontWeight.w700, color: p.onSurface)),
                ]),
              ),
            ),
          ),
        ),
        if (state.attachments.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in state.attachments)
              Stack(children: [
                Tooltip(
                    message: (a['file_name'] ?? context.l10n.tasksOpenPhoto)
                        .toString(),
                    child: InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () =>
                            _openAttachment((a['url'] ?? '').toString()),
                        child: ClipRRect(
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
                              child: Icon(Icons.broken_image_outlined,
                                  color: p.ink3),
                            ),
                          ),
                        ))),
                if (_canDeleteAttachment(context, a))
                  Positioned(
                    top: 0,
                    right: 0,
                    child: _attachmentDeleteButton(p, a),
                  ),
              ]),
          ]),
        ],
      ]),
    );

    // --- Yorumlar kartı -----------------------------------------------------
    final commentsCard = Container(
      decoration: _cardDeco(p, 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionLabel(p, context.l10n.tasksSectionComments),
        const SizedBox(height: 4),
        if (state.comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(context.l10n.tasksNoComments,
                style: context.type.bodySm.copyWith(color: p.ink3)),
          ),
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
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((c['body'] ?? '').toString(),
                          style: context.type.bodySm.copyWith(height: 1.5)),
                      if (_commentMeta(c).isNotEmpty)
                        Text(_commentMeta(c), style: context.type.caption),
                    ]),
              ),
            ]),
          ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _comment,
              enabled: !_sending,
              textInputAction: TextInputAction.send,
              decoration: InputDecoration(
                  isDense: true, hintText: context.l10n.tasksCommentHint),
              onSubmitted: (_) => _sendComment(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: context.l10n.tasksCommentSend,
            onPressed: _sending ? null : _sendComment,
            icon: _sending
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: p.onPrimary))
                : const Icon(Icons.send, size: 18),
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

    return RefreshIndicator(
        onRefresh: () => context.read<TaskDetailCubit>().load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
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
        ));
  }

  BoxDecoration _cardDeco(AppPalette p, double radius) => BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      );

  Widget _sectionLabel(AppPalette p, String t) => Text(
        t.toUpperCase(),
        style: context.type.caption
            .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6),
      );

  Widget _infoRow(AppPalette p, String label, String value,
          {bool last = false, Color? valueColor}) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: p.line)),
        ),
        child: Row(children: [
          Text(label,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w400, color: p.ink3)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: context.type.bodySm.copyWith(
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
            style: context.type.caption
                .copyWith(fontWeight: FontWeight.w800, color: fg)),
      );

  Widget _statusChip(AppPalette p, String status) {
    final label = taskStatusLabel(context.l10n, status);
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
    final label = taskPriorityLabel(context.l10n, priority);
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
