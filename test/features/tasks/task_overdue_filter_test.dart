import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/tasks/data/task.dart';
import 'package:hanio_app/features/tasks/logic/task_list_cubit.dart';

Task _t(String id, String? due, {String status = 'todo'}) =>
    Task(id: id, title: id, status: status, priority: 'normal', dueDate: due);

void main() {
  test('filterOverdueTasks: yalniz gecikmis acik gorevler, en eski once', () {
    final now = DateTime(2026, 10, 12, 10);
    final r = filterOverdueTasks([
      _t('gelecek', DateTime(2026, 10, 13).toUtc().toIso8601String()),
      _t('dun', DateTime(2026, 10, 11, 9).toUtc().toIso8601String()),
      _t('gecen-hafta', DateTime(2026, 10, 5, 9).toUtc().toIso8601String()),
      _t('bitmis', DateTime(2026, 10, 1).toUtc().toIso8601String(),
          status: 'done'),
      _t('tarihsiz', null),
    ], now: now);
    expect(r.map((t) => t.id), ['gecen-hafta', 'dun']);
  });
}
