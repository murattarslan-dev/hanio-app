import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../config/module_registry.dart';
import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../crud/presentation/widgets/crud_form.dart';
import '../data/task.dart';
import '../data/task_repository.dart';
import '../logic/task_list_cubit.dart';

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

class TasksListPage extends StatelessWidget {
  const TasksListPage({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TaskListCubit(TaskRepository()),
      child: isWide(context) ? const _WebView() : const _MobileView(),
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
    ('', 'Tümü'), ('todo', 'Yapılacak'), ('in_progress', 'Devam'), ('done', 'Tamamlandı'),
  ];
  @override
  Widget build(BuildContext context) {
    final current = context.select((TaskListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        for (final f in _filters) Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(label: Text(f.$2), selected: current == f.$1, onSelected: (_) => context.read<TaskListCubit>().setFilter(f.$1)),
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
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(children: [
          Text('Görevler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 6),
          BlocBuilder<TaskListCubit, TaskListState>(builder: (_, s) => Text('· ${s.total}', style: TextStyle(color: scheme.outline, fontSize: 12))),
          const Spacer(),
          FilledButton.icon(onPressed: () => _openCreate(context), icon: const Icon(Icons.add), label: const Text('Ekle')),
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
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, state) {
        if (state.status == TaskListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == TaskListStatus.error) return _errBox(context, state.error);
        Widget head(String t, int flex, {bool r = false}) => Expanded(flex: flex, child: Text(t, textAlign: r ? TextAlign.right : TextAlign.left, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.outline, letterSpacing: .4)));
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Container(
            decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: scheme.surfaceContainerHighest.withValues(alpha: .4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [head('GÖREV', 5), head('ÖNCELİK', 2), head('BİTİŞ', 2), head('DURUM', 2, r: true), const SizedBox(width: 34)]),
              ),
              Expanded(
                child: state.items.isEmpty
                    ? Center(child: Text('Görev yok', style: TextStyle(color: scheme.outline)))
                    : ListView.separated(itemCount: state.items.length, separatorBuilder: (_, __) => Divider(height: 1, color: scheme.outlineVariant), itemBuilder: (_, i) => _row(context, state.items[i])),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, Task t) {
    final scheme = Theme.of(context).colorScheme;
    final sc = _statusColors[t.status] ?? scheme.outline;
    final pc = _priorityColors[t.priority] ?? scheme.outline;
    return InkWell(
      onTap: () => context.go('/m/tasks/${t.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(flex: 5, child: Row(children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: sc, shape: BoxShape.circle)),
            const SizedBox(width: 11),
            Flexible(child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
          ])),
          Expanded(flex: 2, child: Text(taskPriorityLabels[t.priority] ?? t.priority, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: pc))),
          Expanded(flex: 2, child: Text(t.dueDate?.split('T').first ?? '—', style: TextStyle(fontSize: 12.5, color: scheme.outline))),
          Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: _tag(taskStatusLabels[t.status] ?? t.status, sc))),
          SizedBox(width: 34, child: Icon(Icons.chevron_right, size: 18, color: scheme.outline)),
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
      appBar: AppBar(title: const Text('Görevler'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home'))),
      floatingActionButton: FloatingActionButton(onPressed: () => _openCreate(context), child: const Icon(Icons.add)),
      bottomNavigationBar: const _Pager(),
      body: const Column(children: [_FilterBar(), Expanded(child: _Cards())]),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, state) {
        if (state.status == TaskListStatus.loading && state.items.isEmpty) return const Center(child: CircularProgressIndicator());
        if (state.status == TaskListStatus.error) return _errBox(context, state.error);
        if (state.items.isEmpty) return Center(child: Text('Görev yok', style: TextStyle(color: scheme.outline)));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
          itemCount: state.items.length,
          itemBuilder: (_, i) => _card(context, state.items[i]),
        );
      },
    );
  }

  Widget _card(BuildContext context, Task t) {
    final scheme = Theme.of(context).colorScheme;
    final sc = _statusColors[t.status] ?? scheme.outline;
    final pc = _priorityColors[t.priority] ?? scheme.outline;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.go('/m/tasks/${t.id}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: sc, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(child: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                const SizedBox(width: 8),
                _tag(taskStatusLabels[t.status] ?? t.status, sc),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Text(taskPriorityLabels[t.priority] ?? t.priority, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: pc)),
                const Spacer(),
                if (t.dueDate != null) Row(children: [
                  Icon(Icons.event_outlined, size: 14, color: scheme.outline),
                  const SizedBox(width: 4),
                  Text(t.dueDate!.split('T').first, style: TextStyle(fontSize: 12, color: scheme.outline)),
                ]),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

Widget _tag(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
    );

Widget _errBox(BuildContext context, String? err) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err ?? 'Hata'),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => context.read<TaskListCubit>().load(), child: const Text('Tekrar dene')),
      ]),
    );

class _Pager extends StatelessWidget {
  const _Pager();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, s) {
        if (s.total == 0) return const SizedBox.shrink();
        final cubit = context.read<TaskListCubit>();
        final from = (s.page - 1) * s.pageSize + 1;
        final to = (s.page * s.pageSize).clamp(0, s.total);
        Widget nav(IconData ic, bool on, VoidCallback cb) => IconButton(visualDensity: VisualDensity.compact, onPressed: on ? cb : null, icon: Icon(ic, size: 20));
        return Container(
          decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outlineVariant))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                Text('$from–$to / ${s.total}', style: TextStyle(fontSize: 12, color: scheme.outline)),
                const Spacer(),
                nav(Icons.chevron_left, s.page > 1, () => cubit.setPage(s.page - 1)),
                Text('${s.page} / ${s.totalPages}', style: const TextStyle(fontWeight: FontWeight.w600)),
                nav(Icons.chevron_right, s.page < s.totalPages, () => cubit.setPage(s.page + 1)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
