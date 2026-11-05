import '../../../l10n/l10n.dart';

/// Gorev durumlari (API `status`), segment sirasiyla.
const taskStatuses = ['todo', 'in_progress', 'done'];

/// Gorev durumu -> yerel etiket; bilinmeyen deger oldugu gibi doner.
String taskStatusLabel(AppLocalizations l, String status) => switch (status) {
      'todo' => l.tasksStatusTodo,
      'in_progress' => l.tasksStatusInProgress,
      'done' => l.tasksStatusDone,
      _ => status,
    };

/// Gorev onceligi -> yerel etiket; bilinmeyen deger oldugu gibi doner.
String taskPriorityLabel(AppLocalizations l, String priority) =>
    switch (priority) {
      'low' => l.tasksPriorityLow,
      'normal' => l.tasksPriorityNormal,
      'high' => l.tasksPriorityHigh,
      _ => priority,
    };
