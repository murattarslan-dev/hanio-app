import 'package:equatable/equatable.dart';

/// Bildirim kutusundaki tek kayit (GET /notifications).
class NotificationItem extends Equatable {
  const NotificationItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.targetType,
    this.targetId,
    this.readAt,
    required this.createdAt,
    this.data = const {},
  });

  final String id;
  final String kind; // sign.signed | sign.declined | report.daily
  final String title;
  final String body;
  final String? targetType; // order | report | null
  final String? targetId;
  final DateTime? readAt;
  final DateTime createdAt;

  /// Ek icerik (orn. gunluk rapor). Liste yanitinda da gelir.
  final Map<String, dynamic> data;

  bool get isRead => readAt != null;

  NotificationItem markedRead(DateTime at) => NotificationItem(
        id: id,
        kind: kind,
        title: title,
        body: body,
        targetType: targetType,
        targetId: targetId,
        readAt: readAt ?? at,
        createdAt: createdAt,
        data: data,
      );

  factory NotificationItem.fromJson(Map<String, dynamic> j) {
    String? str(Object? v) {
      final s = v?.toString() ?? '';
      return s.isEmpty ? null : s;
    }

    return NotificationItem(
      id: '${j['id']}',
      kind: '${j['kind'] ?? ''}',
      title: '${j['title'] ?? ''}',
      body: '${j['body'] ?? ''}',
      targetType: str(j['target_type']),
      targetId: str(j['target_id']),
      readAt: DateTime.tryParse(str(j['read_at']) ?? '')?.toLocal(),
      createdAt: DateTime.tryParse(str(j['created_at']) ?? '')?.toLocal() ??
          DateTime.now(),
      data: j['data'] is Map
          ? Map<String, dynamic>.from(j['data'] as Map)
          : const {},
    );
  }

  @override
  List<Object?> get props =>
      [id, kind, title, body, targetType, targetId, readAt, createdAt];
}

/// Tur bazli push tercihi (GET/PUT /notifications/prefs).
class NotificationPref extends Equatable {
  const NotificationPref({required this.kind, required this.pushEnabled});

  final String kind;
  final bool pushEnabled;

  factory NotificationPref.fromJson(Map<String, dynamic> j) => NotificationPref(
      kind: '${j['kind'] ?? ''}', pushEnabled: j['push_enabled'] != false);

  Map<String, dynamic> toJson() => {'kind': kind, 'push_enabled': pushEnabled};

  @override
  List<Object?> get props => [kind, pushEnabled];
}
