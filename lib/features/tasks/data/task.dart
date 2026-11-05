import '../../../l10n/l10n.dart';

class Task {
  const Task({
    required this.id,
    required this.title,
    required this.status,
    required this.priority,
    this.description,
    this.dueDate,
    this.requiresMediaOnComplete = false,
  });

  final String id;
  final String title;
  final String status; // todo | in_progress | done
  final String priority; // low | normal | high
  final String? description;
  final String? dueDate;
  final bool requiresMediaOnComplete;

  /// Bitis zamani YEREL saatte. API UTC doner ("...T11:00:00Z"); dogrudan
  /// gosterilirse Turkiye'de 3 saat geri gorunur.
  DateTime? get due => parseTaskDue(dueDate);

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        status: (j['status'] ?? 'todo').toString(),
        priority: (j['priority'] ?? 'normal').toString(),
        description: j['description']?.toString(),
        dueDate: j['due_date']?.toString(),
        requiresMediaOnComplete: j['requires_media_on_complete'] == true,
      );
}

/// Durum etiketleri (etkin dil).
Map<String, String> get taskStatusLabels => {
      'todo': l10nCurrent.tasksStatusTodo,
      'in_progress': l10nCurrent.tasksStatusInProgress,
      'done': l10nCurrent.tasksStatusDone,
    };

/// Oncelik etiketleri (etkin dil).
Map<String, String> get taskPriorityLabels => {
      'low': l10nCurrent.tasksPriorityLow,
      'normal': l10nCurrent.tasksPriorityNormal,
      'high': l10nCurrent.tasksPriorityHigh,
    };

/// API'nin due_date degerini yerel saate cevirir (bos/gecersizse null).
DateTime? parseTaskDue(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();

/// Yalniz gun girilmis gorev (saat 00:00) saatsiz gosterilir.
bool taskDueHasTime(DateTime d) => d.hour != 0 || d.minute != 0;

String _hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// "Bugün 14:30", "Yarın", "Dün 09:00", "9 Eki 17:00", "9 Eki 2027".
String formatTaskDue(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final diff = DateTime(d.year, d.month, d.day)
      .difference(DateTime(n.year, n.month, n.day))
      .inDays;
  final l = l10nCurrent;
  final day = switch (diff) {
    0 => l.tasksDueToday,
    1 => l.tasksDueTomorrow,
    -1 => l.tasksDueYesterday,
    _ =>
      '${d.day} ${l.calendarMonthShort('${d.month}')}${d.year != n.year ? ' ${d.year}' : ''}',
  };
  return taskDueHasTime(d) ? '$day ${_hm(d)}' : day;
}

/// Bitisi gecmis ve tamamlanmamis mi. Saatsiz gorev gun sonuna kadar gecikmez.
bool isTaskOverdue(DateTime? due, String status, {DateTime? now}) {
  if (due == null || status == 'done') return false;
  final n = now ?? DateTime.now();
  final limit =
      taskDueHasTime(due) ? due : DateTime(due.year, due.month, due.day + 1);
  return limit.isBefore(n);
}
