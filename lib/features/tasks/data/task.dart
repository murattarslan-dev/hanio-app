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

const taskStatusLabels = {
  'todo': 'Yapılacak',
  'in_progress': 'Devam ediyor',
  'done': 'Tamamlandı',
};

const taskPriorityLabels = {
  'low': 'Düşük',
  'normal': 'Normal',
  'high': 'Yüksek',
};
