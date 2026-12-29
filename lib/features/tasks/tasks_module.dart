import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/tasks_list_page.dart';
import 'presentation/task_detail_page.dart';

/// Gorevler modulunun disa actigi TEK yuzey.
class TaskRoutes {
  TaskRoutes._();
  static const list = '/home/m/tasks';

  /// Gecikmis (bitisi gecmis, tamamlanmamis) gorevler filtreli liste.
  static const overdue = '/home/m/tasks?filter=overdue';
  static String detail(String id) => '/home/m/tasks/$id';
}

List<RouteBase> taskRoutes() => [
      GoRoute(
        path: 'm/tasks',
        pageBuilder: (_, s) {
          final f = s.uri.queryParameters['filter'] ?? '';
          return fadePage(s, TasksListPage(initialFilter: f),
              key: 'm-tasks-$f');
        },
        routes: [
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, TaskDetailPage(id: s.pathParameters['id']!),
                key: 'task-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension TaskNav on BuildContext {
  void goTasks() => go(TaskRoutes.list);
  void goTasksOverdue() => go(TaskRoutes.overdue);
  void goTaskDetail(String id) => go(TaskRoutes.detail(id));

  /// Bulunulan ekranin (or. asistan sohbeti) ustune acar; geri oraya doner.
  Future<void> pushTaskDetail(String id) => push<void>(TaskRoutes.detail(id));
}
