import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import 'notification_item.dart';

class NotificationRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// Yeniden eskiye; [unread] okunmamis sayisi (rozet).
  Future<({List<NotificationItem> items, int total, int unread})> list(
      {int page = 1, int limit = 20}) async {
    final resp = await _dio
        .get('/notifications', queryParameters: {'page': page, 'limit': limit});
    final data = (resp.data['data'] as List?) ?? const [];
    final meta = resp.data['meta'] as Map? ?? const {};
    return (
      items: data
          .map((e) =>
              NotificationItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      total: (meta['total'] as num?)?.toInt() ?? data.length,
      unread: (meta['unread_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Tekil kayit (data dahil; orn. gunluk rapor).
  Future<NotificationItem> get(String id) async {
    final resp = await _dio.get('/notifications/$id');
    return NotificationItem.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }

  Future<int> unreadCount() async {
    final resp = await _dio.get('/notifications/unread-count');
    return ((resp.data['data'] as Map?)?['count'] as num?)?.toInt() ?? 0;
  }

  /// Okundu yapar; guncel okunmamis sayisini dondurur.
  Future<int> markRead(String id) async {
    final resp = await _dio.post('/notifications/$id/read');
    return ((resp.data['data'] as Map?)?['unread_count'] as num?)?.toInt() ?? 0;
  }

  Future<void> markAllRead() async {
    await _dio.post('/notifications/read-all');
  }

  Future<List<NotificationPref>> prefs() async {
    final resp = await _dio.get('/notifications/prefs');
    final data = (resp.data['data'] as List?) ?? const [];
    return data
        .map((e) =>
            NotificationPref.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<NotificationPref>> savePrefs(List<NotificationPref> prefs) async {
    final resp = await _dio
        .put('/notifications/prefs', data: [for (final p in prefs) p.toJson()]);
    final data = (resp.data['data'] as List?) ?? const [];
    return data
        .map((e) =>
            NotificationPref.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
