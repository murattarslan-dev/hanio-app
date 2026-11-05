import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/notifications/data/notification_item.dart';
import 'package:hanio_app/features/notifications/data/notification_repository.dart';
import 'package:hanio_app/features/notifications/logic/daily_report_cubit.dart';
import 'package:hanio_app/features/notifications/logic/notification_prefs_cubit.dart';
import 'package:hanio_app/features/notifications/logic/notifications_cubit.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

NotificationItem _n(String id, {bool read = false}) => NotificationItem(
      id: id,
      kind: 'sign.signed',
      title: 'Teklif imzalandı',
      body: 'ORD-$id',
      targetType: 'order',
      targetId: 'o$id',
      readAt: read ? DateTime(2026, 10, 20) : null,
      createdAt: DateTime(2026, 10, 20),
    );

/// Bellek ici sahte repository (API'ye gitmez).
class _FakeRepo implements NotificationRepository {
  _FakeRepo(this.all);

  final List<NotificationItem> all;
  final read = <String>[];
  bool failSave = false;
  bool failPage2 = false;
  List<NotificationPref> savedPrefs = const [
    NotificationPref(kind: 'sign.signed', pushEnabled: true),
    NotificationPref(kind: 'sign.declined', pushEnabled: true),
  ];

  int get _unread => all.where((n) => !n.isRead && !read.contains(n.id)).length;

  @override
  Future<({List<NotificationItem> items, int total, int unread})> list(
      {int page = 1, int limit = 20}) async {
    if (failPage2 && page > 1) throw Exception('ag hatasi');
    final start = (page - 1) * limit;
    final items = all.skip(start).take(limit).toList();
    return (items: items, total: all.length, unread: _unread);
  }

  @override
  Future<NotificationItem> get(String id) async =>
      all.firstWhere((n) => n.id == id);

  @override
  Future<int> unreadCount() async => _unread;

  @override
  Future<int> markRead(String id) async {
    read.add(id);
    return _unread;
  }

  @override
  Future<void> markAllRead() async => read.addAll(all.map((n) => n.id));

  @override
  Future<List<NotificationPref>> prefs() async => savedPrefs;

  @override
  Future<List<NotificationPref>> savePrefs(List<NotificationPref> prefs) async {
    if (failSave) throw Exception('ag hatasi');
    savedPrefs = [
      for (final p in savedPrefs)
        prefs.firstWhere((x) => x.kind == p.kind, orElse: () => p),
    ];
    return savedPrefs;
  }
}

void main() {
  group('NotificationsCubit', () {
    test('yukler, sayfa sayfa devam eder, rozeti bildirir', () async {
      final repo =
          _FakeRepo([for (var i = 0; i < 25; i++) _n('$i', read: i >= 3)]);
      final badges = <int>[];
      final c = NotificationsCubit(repo, onUnread: badges.add);
      await _settle();
      expect(c.state.items.length, NotificationsCubit.pageSize);
      expect(c.state.hasMore, isTrue);
      expect(c.state.unread, 3);
      await c.loadMore();
      expect(c.state.items.length, 25);
      expect(c.state.hasMore, isFalse);
      expect(badges.last, 3);
      await c.close();
    });

    test('sonraki sayfa hatasi: hata satiri, tekrar dene ile devam', () async {
      final repo = _FakeRepo([for (var i = 0; i < 25; i++) _n('$i')])
        ..failPage2 = true;
      final c = NotificationsCubit(repo);
      await _settle();
      await c.loadMore();
      expect(c.state.loadingMore, isFalse);
      expect(c.state.loadMoreError, isNotNull);
      expect(c.state.items.length, NotificationsCubit.pageSize);
      // Kaydirma tekrar tetiklese de otomatik denemez.
      repo.failPage2 = false;
      await c.loadMore();
      expect(c.state.items.length, NotificationsCubit.pageSize);
      await c.loadMore(retry: true);
      expect(c.state.loadMoreError, isNull);
      expect(c.state.items.length, 25);
      await c.close();
    });

    test('okundu: iyimser guncelleme + sunucu sayisi', () async {
      final repo = _FakeRepo([_n('1'), _n('2')]);
      final badges = <int>[];
      final c = NotificationsCubit(repo, onUnread: badges.add);
      await _settle();
      await c.markRead(c.state.items.first);
      expect(repo.read, ['1']);
      expect(c.state.items.first.isRead, isTrue);
      expect(c.state.unread, 1);
      expect(badges.last, 1);
      // Okunmus kayit tekrar istek atmaz.
      await c.markRead(c.state.items.first);
      expect(repo.read, ['1']);
      await c.close();
    });

    test('tumunu okundu', () async {
      final repo = _FakeRepo([_n('1'), _n('2')]);
      final badges = <int>[];
      final c = NotificationsCubit(repo, onUnread: badges.add);
      await _settle();
      expect(await c.markAllRead(), isNull);
      expect(c.state.items.every((n) => n.isRead), isTrue);
      expect(c.state.unread, 0);
      expect(badges.last, 0);
      await c.close();
    });
  });

  group('DailyReportCubit', () {
    NotificationItem report({bool read = false}) => NotificationItem(
          id: 'r1',
          kind: 'report.daily',
          title: 'Günlük rapor · 20 Ekim',
          body: 'b',
          targetType: 'report',
          readAt: read ? DateTime(2026, 10, 20) : null,
          createdAt: DateTime(2026, 10, 20, 10),
          data: const {'day': '2026-10-20', 'due_count': 3, 'visits_total': 2},
        );

    test('yukler, raporu cozer, okunmamissa okundu yapar', () async {
      final repo = _FakeRepo([report(), _n('2')]);
      final badges = <int>[];
      final c = DailyReportCubit(repo, 'r1', onUnread: badges.add);
      await _settle();
      await _settle();
      expect(c.state.loading, isFalse);
      expect(c.state.report!.dueCount, 3);
      expect(c.state.report!.visitsTotal, 2);
      expect(repo.read, ['r1']);
      expect(badges.last, 1);
      await c.close();
    });

    test('okunmus rapor tekrar istek atmaz; bulunamazsa hata', () async {
      final repo = _FakeRepo([report(read: true)]);
      final ok = DailyReportCubit(repo, 'r1');
      await _settle();
      expect(repo.read, isEmpty);
      await ok.close();
      final missing = DailyReportCubit(repo, 'yok');
      await _settle();
      expect(missing.state.item, isNull);
      expect(missing.state.error, isNotNull);
      await missing.close();
    });
  });

  group('NotificationPrefsCubit', () {
    test('tercih kaydedilir', () async {
      final repo = _FakeRepo(const []);
      final c = NotificationPrefsCubit(repo);
      await _settle();
      expect(await c.toggle('sign.declined', false), isNull);
      expect(
          c.state.prefs
              .firstWhere((p) => p.kind == 'sign.declined')
              .pushEnabled,
          isFalse);
      expect(c.state.saving, isEmpty);
      await c.close();
    });

    test('hata olursa eski deger geri gelir', () async {
      final repo = _FakeRepo(const [])..failSave = true;
      final c = NotificationPrefsCubit(repo);
      await _settle();
      expect(await c.toggle('sign.signed', false), isNotNull);
      expect(
          c.state.prefs.firstWhere((p) => p.kind == 'sign.signed').pushEnabled,
          isTrue);
      await c.close();
    });
  });
}
