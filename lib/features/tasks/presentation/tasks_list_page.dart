import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/router/route_reload.dart';
import '../../../core/shell/shell_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/task.dart';
import '../data/task_repository.dart';
import '../logic/task_list_cubit.dart';
import '../tasks_module.dart';

// Durum çipi renkleri (zemin, metin) — palette token'larından.
(Color, Color) _statusChip(AppPalette p, String status) {
  switch (status) {
    case 'done':
      return (p.primaryTint, p.primaryInk);
    case 'in_progress':
      return (p.accentBg, p.accentInk);
    default:
      return (p.surfaceAlt, p.ink2);
  }
}

// Öncelik çipi renkleri (zemin, metin).
(Color, Color) _priorityChip(AppPalette p, String priority) {
  switch (priority) {
    case 'high':
      return (p.dangerBg, p.danger);
    case 'normal':
      return (p.primaryTint, p.primaryInk);
    default:
      return (p.surfaceAlt, p.ink2);
  }
}

const _months = [
  '',
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String _dayLabel(String key) {
  if (key.isEmpty) return 'Tarihsiz';
  final d = DateTime.tryParse(key);
  if (d == null) return key;
  return '${d.day} ${_months[d.month]}';
}

class TasksListPage extends StatelessWidget {
  const TasksListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TaskListCubit(TaskRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<TaskListCubit>().load(),
        child: isWide(context) ? const _WebView() : const _MobileView(),
      ),
    );
  }
}

Future<void> _openCreate(BuildContext context) async {
  final cfg = moduleByKey('tasks')!;
  final repo = TaskRepository();
  await openCrudForm(context, config: cfg, onSave: (b) async {
    try {
      await repo.create(b);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  });
  if (context.mounted) context.read<TaskListCubit>().load();
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();
  static const _filters = [
    ('', 'Tümü'),
    ('todo', 'Yapılacak'),
    ('in_progress', 'Devam'),
    ('done', 'Tamamlandı'),
  ];
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final current = context.select((TaskListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(children: [
        for (final f in _filters)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => context.read<TaskListCubit>().setFilter(f.$1),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: current == f.$1 ? p.primary : p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: current == f.$1 ? p.primary : p.line2),
                ),
                child: Text(
                  f.$2,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: current == f.$1 ? p.onPrimary : p.ink2,
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

// DESKTOP
class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.line))),
        child: Row(children: [
          Text('Görevler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<TaskListCubit, TaskListState>(
              builder: (_, s) => Text('· ${s.total}',
                  style: TextStyle(color: p.ink3, fontSize: 12))),
          const Spacer(),
          FilledButton.icon(
              onPressed: () => _openCreate(context),
              icon: const Icon(Icons.add),
              label: const Text('Ekle')),
        ]),
      ),
      const _FilterBar(),
      const Expanded(child: _Table()),
      const _Pager(),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, state) {
        if (state.status == TaskListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == TaskListStatus.error) {
          return _errBox(context, state.error);
        }
        Widget head(String t, int flex, {bool r = false}) => Expanded(
            flex: flex,
            child: Text(t,
                textAlign: r ? TextAlign.right : TextAlign.left,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.ink3,
                    letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: p.surfaceAlt,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  head('GÖREV', 5),
                  head('ÖNCELİK', 2),
                  head('BİTİŞ', 2),
                  head('DURUM', 2, r: true),
                  const SizedBox(width: 34)
                ]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(
                        child:
                            Text('Görev yok', style: TextStyle(color: p.ink3)))
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: p.line),
                        itemBuilder: (_, i) => _row(context, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Task t) {
    final p = context.palette;
    final st = _statusChip(p, t.status);
    final pr = _priorityChip(p, t.priority);
    return InkWell(
      onTap: () => context.goTaskDetail(t.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
              flex: 5,
              child: Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: st.$2, shape: BoxShape.circle)),
                const SizedBox(width: 11),
                Flexible(
                    child: Text(t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: p.onSurface))),
              ])),
          Expanded(
              flex: 2,
              child: Text(taskPriorityLabels[t.priority] ?? t.priority,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: pr.$2))),
          Expanded(
            flex: 2,
            child: Text(t.due == null ? '—' : formatTaskDue(t.due!),
                style: TextStyle(
                    fontSize: 12.5,
                    color: isTaskOverdue(t.due, t.status) ? p.danger : p.ink3,
                    fontWeight: isTaskOverdue(t.due, t.status)
                        ? FontWeight.w700
                        : null)),
          ),
          Expanded(
              flex: 2,
              child: Align(
                  alignment: Alignment.centerRight,
                  child: _tag(
                      taskStatusLabels[t.status] ?? t.status, st.$1, st.$2))),
          SizedBox(
              width: 34,
              child: Icon(Icons.chevron_right, size: 18, color: p.ink3)),
        ]),
      ),
    );
  }
}

// MOBILE
class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ShellAppBarActions(
        actions: () => [ShellAddAction(onPressed: () => _openCreate(context))],
        child:
            const Column(children: [_FilterBar(), Expanded(child: _Cards())]),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, state) {
        if (state.status == TaskListStatus.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == TaskListStatus.error) {
          return _errBox(context, state.error);
        }
        if (state.items.isEmpty) {
          return Center(
              child: Text('Görev yok', style: TextStyle(color: p.ink3)));
        }

        // Görevleri bitiş gününe göre grupla (gerçek dueDate verisinden).
        final groups = <String, List<Task>>{};
        final order = <String>[];
        for (final t in state.items) {
          // Yerel gune gore (UTC metninden kesmek gece yarisina yakin gorevleri kaydirirdi).
          final d = t.due;
          final key = d == null
              ? ''
              : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          if (!groups.containsKey(key)) {
            groups[key] = <Task>[];
            order.add(key);
          }
          groups[key]!.add(t);
        }

        final children = <Widget>[];
        for (final key in order) {
          final items = groups[key]!;
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _groupHeader(p, key, items.length),
              const SizedBox(height: 10),
              for (final t in items) _row(context, p, t),
            ]),
          ));
        }
        children.add(const _Pager());

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
          children: children,
        );
      },
    );
  }

  Widget _groupHeader(AppPalette p, String key, int count) => Row(children: [
        Text(
          _dayLabel(key).toUpperCase(),
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: p.ink3),
        ),
        const SizedBox(width: 10),
        Expanded(child: Container(height: 1, color: p.line)),
        const SizedBox(width: 10),
        Text('$count',
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: p.ink3)),
      ]);

  Widget _row(BuildContext context, AppPalette p, Task t) {
    final done = t.status == 'done';
    final overdue = isTaskOverdue(t.due, t.status);
    final st = _statusChip(p, t.status);
    final pr = _priorityChip(p, t.priority);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => context.goTaskDetail(t.id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: p.line),
              boxShadow: p.shadowSm,
            ),
            child: Row(children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: done ? p.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                  border:
                      Border.all(color: done ? p.primary : p.line2, width: 1.5),
                ),
                child: done
                    ? Icon(Icons.check, size: 15, color: p.onPrimary)
                    : null,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: p.onSurface,
                          decoration: done
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(children: [
                        Icon(Icons.flag_outlined, size: 13, color: pr.$2),
                        const SizedBox(width: 5),
                        Text(taskPriorityLabels[t.priority] ?? t.priority,
                            style: TextStyle(fontSize: 12, color: p.ink3)),
                        if (t.due != null && taskDueHasTime(t.due!)) ...[
                          const SizedBox(width: 10),
                          Icon(Icons.schedule,
                              size: 13, color: overdue ? p.danger : p.ink3),
                          const SizedBox(width: 4),
                          Text(
                            '${t.due!.hour.toString().padLeft(2, '0')}:${t.due!.minute.toString().padLeft(2, '0')}',
                            style: TextStyle(
                                fontSize: 12,
                                color: overdue ? p.danger : p.ink3,
                                fontWeight: overdue ? FontWeight.w700 : null),
                          ),
                        ],
                        if (overdue) ...[
                          const SizedBox(width: 8),
                          Text('Gecikti',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: p.danger,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ]),
                    ]),
              ),
              const SizedBox(width: 8),
              _tag(taskStatusLabels[t.status] ?? t.status, st.$1, st.$2),
            ]),
          ),
        ),
      ),
    );
  }
}

Widget _tag(String t, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(t,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
    );

Widget _errBox(BuildContext context, String? err) {
  final p = context.palette;
  return Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.error_outline, color: p.danger, size: 34),
      const SizedBox(height: 10),
      Text(err ?? 'Hata', style: TextStyle(color: p.ink2)),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => context.read<TaskListCubit>().load(),
          child: const Text('Tekrar dene')),
    ]),
  );
}

class _Pager extends StatelessWidget {
  const _Pager();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<TaskListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget nav(IconData ic, bool on, VoidCallback cb) => IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: on ? cb : null,
            icon: Icon(ic, size: 20));
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(children: [
            Text('$from–$to / ${s.total}',
                style: TextStyle(fontSize: 12, color: p.ink3)),
            const Spacer(),
            nav(Icons.chevron_left, s.page > 1,
                () => cubit.setPage(s.page - 1)),
            Text('${s.page} / ${s.totalPages}',
                style:
                    TextStyle(fontWeight: FontWeight.w600, color: p.onSurface)),
            nav(Icons.chevron_right, s.page < s.totalPages,
                () => cubit.setPage(s.page + 1)),
          ]),
        );
      },
    );
  }
}
