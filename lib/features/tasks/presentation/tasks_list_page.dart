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
  await openCrudForm(
    context,
    config: cfg,
    onSave: (b) async {
      try {
        await repo.create(b);
        return null;
      } catch (e) {
        return apiErrorMessage(e);
      }
    },
  );
  if (context.mounted) context.read<TaskListCubit>().load();
}

class _MobileView extends StatelessWidget {
  const _MobileView();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gorevler'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreate(context),
        child: const Icon(Icons.add),
      ),
      body: const Column(children: [_FilterBar(), Expanded(child: _TaskList())]),
    );
  }
}

class _WebView extends StatelessWidget {
  const _WebView();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Text('Gorevler', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => _openCreate(context),
                icon: const Icon(Icons.add),
                label: const Text('Ekle'),
              ),
            ],
          ),
        ),
        const _FilterBar(),
        const Expanded(child: _TaskList()),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();
  static const _filters = [
    ('', 'Tumu'),
    ('todo', 'Yapilacak'),
    ('in_progress', 'Devam'),
    ('done', 'Tamamlandi'),
  ];
  @override
  Widget build(BuildContext context) {
    final current = context.select((TaskListCubit c) => c.state.filter);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (final f in _filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(f.$2),
                selected: current == f.$1,
                onSelected: (_) => context.read<TaskListCubit>().setFilter(f.$1),
              ),
            ),
        ],
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList();

  Color _statusColor(String s) => switch (s) {
        'done' => const Color(0xFF059669),
        'in_progress' => const Color(0xFF2563EB),
        _ => const Color(0xFF9CA3AF),
      };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TaskListCubit, TaskListState>(
      builder: (context, state) {
        switch (state.status) {
          case TaskListStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case TaskListStatus.error:
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(state.error ?? 'Hata'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => context.read<TaskListCubit>().load(),
                    child: const Text('Tekrar dene')),
              ]),
            );
          case TaskListStatus.loaded:
            if (state.items.isEmpty) {
              return Center(
                  child: Text('Gorev yok',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline)));
            }
            return RefreshIndicator(
              onRefresh: () => context.read<TaskListCubit>().load(),
              child: ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final t = state.items[i];
                  return ListTile(
                    title: Text(t.title),
                    subtitle: Text(
                        '${taskPriorityLabels[t.priority] ?? t.priority}'
                        '${t.dueDate != null ? '  ·  ${t.dueDate!.split('T').first}' : ''}'),
                    trailing: Chip(
                      label: Text(taskStatusLabels[t.status] ?? t.status,
                          style: const TextStyle(fontSize: 12, color: Colors.white)),
                      backgroundColor: _statusColor(t.status),
                      visualDensity: VisualDensity.compact,
                      side: BorderSide.none,
                    ),
                    onTap: () => context.go('/m/tasks/${t.id}'),
                  );
                },
              ),
            );
        }
      },
    );
  }
}
