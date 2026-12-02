import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/push/push_service.dart';
import 'package:hanio_app/features/notifications/data/daily_report.dart';
import 'package:hanio_app/features/notifications/data/notification_item.dart';
import 'package:hanio_app/features/notifications/logic/notification_labels.dart';
import 'package:hanio_app/features/notifications/logic/notification_target.dart';
import 'package:hanio_app/features/notifications/notifications_module.dart';
import 'package:hanio_app/features/orders/orders_module.dart';

void main() {
  test('KDV taslagi bildirimi odeme detayini acar', () {
    final t = notificationTargetFromData(
        {'target_type': 'payment', 'target_id': 'p7', 'notification_id': 'n1'});
    expect(t, const NotificationTarget('payment', 'p7'));
    expect(notificationLocation(t), '/home/m/payments/p7');
  });

  test('tahsilat hatirlatmasi: kimliksiz hedef tahsilat takibini acar', () {
    final t = notificationTargetFromData(
        {'target_type': 'collections', 'notification_id': 'n1'});
    expect(t, const NotificationTarget('collections', ''));
    expect(notificationLocation(t), '/home/m/payments/collections');
  });

  group('bildirim hedefi', () {
    test('siparis hedefi teklif detayina gider', () {
      final t = notificationTargetFromData(
          {'target_type': 'order', 'target_id': 'o1', 'kind': 'sign.signed'});
      expect(t, const NotificationTarget('order', 'o1'));
      expect(notificationLocation(t), OrderRoutes.detail('o1'));
    });

    test('eksik id ya da tur hedefsizdir, kutu acilir', () {
      expect(notificationTargetFromData({'target_type': 'order'}), isNull);
      expect(notificationTargetFromData({'target_id': 'o1'}), isNull);
      expect(notificationTargetFrom(' ', 'o1'), isNull);
      expect(notificationLocation(null), NotificationRoutes.list);
    });

    test('rapor hedefi bildirimin kendi detayini acar (push + kutu ayni)', () {
      final fromPush = notificationTargetFromData({
        'target_type': 'report',
        'notification_id': 'n9',
        'kind': 'report.daily'
      });
      expect(fromPush, const NotificationTarget('report', 'n9'));
      expect(notificationLocation(fromPush), NotificationRoutes.detail('n9'));
      final item = NotificationItem(
          id: 'n9',
          kind: 'report.daily',
          title: 't',
          body: 'b',
          targetType: 'report',
          createdAt: DateTime(2026));
      expect(notificationTargetOf(item), fromPush);
      // notification_id yoksa kutu acilir.
      expect(
          notificationLocation(
              notificationTargetFromData({'target_type': 'report'})),
          NotificationRoutes.list);
      expect(NotificationRoutes.detail('n9'),
          '/home/notifications/n9'); // API webLink ile ayni
    });

    test('siparis kaydinin hedefi target_id', () {
      final item = NotificationItem(
          id: 'n1',
          kind: 'sign.signed',
          title: 't',
          body: 'b',
          targetType: 'order',
          targetId: 'o1',
          createdAt: DateTime(2026));
      expect(
          notificationTargetOf(item), const NotificationTarget('order', 'o1'));
    });

    test('bilinmeyen tur kutuyu acar', () {
      expect(notificationLocation(const NotificationTarget('stock', 's1')),
          NotificationRoutes.list);
    });

    test('web push linki ile ayni adres (API webLink)', () {
      expect(OrderRoutes.detail('abc'), '/home/m/orders/abc');
      expect(NotificationRoutes.list, '/home/notifications');
    });
  });

  group('push data', () {
    test('degerler stringe cevrilir, bos/null atilir', () {
      expect(
          pushDataOf({'target_type': 'order', 'n': 3, 'bos': '', 'yok': null}),
          {'target_type': 'order', 'n': '3'});
    });
  });

  group('etiketler', () {
    final now = DateTime(2026, 10, 20, 12, 0);

    test('zaman etiketi', () {
      expect(
          notificationTimeLabel(now.subtract(const Duration(seconds: 20)), now),
          'Az önce');
      expect(
          notificationTimeLabel(now.subtract(const Duration(minutes: 5)), now),
          '5 dk önce');
      expect(notificationTimeLabel(DateTime(2026, 10, 20, 9, 0), now),
          '3 sa önce');
      expect(notificationTimeLabel(DateTime(2026, 10, 19, 23, 0), now), 'Dün');
      expect(notificationTimeLabel(DateTime(2026, 3, 4), now), '4 Mar');
      expect(notificationTimeLabel(DateTime(2025, 12, 1), now), '01.12.2025');
    });

    test('rozet metni', () {
      expect(unreadBadgeText(0), isNull);
      expect(unreadBadgeText(-1), isNull);
      expect(unreadBadgeText(7), '7');
      expect(unreadBadgeText(100), '99+');
    });

    test('tur basligi', () {
      expect(notificationKindLabel('report.daily'), 'Günlük rapor');
      expect(notificationKindLabel('sign.signed'), 'Teklif imzalandı');
      expect(notificationKindLabel('sign.declined'), 'Teklif reddedildi');
      expect(notificationKindLabel('yeni.tur'), 'yeni.tur');
    });
  });

  group('NotificationItem', () {
    test('API JSON ayrisir, okundu isareti korunur', () {
      final n = NotificationItem.fromJson({
        'id': 'n1',
        'kind': 'sign.declined',
        'title': 'Teklif reddedildi',
        'body': 'ORD-1 reddetti',
        'target_type': 'order',
        'target_id': 'o1',
        'created_at': '2026-10-20T09:00:00Z',
      });
      expect(n.isRead, isFalse);
      expect(n.targetId, 'o1');
      expect(n.createdAt, DateTime.utc(2026, 10, 20, 9).toLocal());
      final r = n.markedRead(DateTime(2026, 10, 20, 13));
      expect(r.isRead, isTrue);
      expect(r.markedRead(DateTime(2026, 10, 21)).readAt, r.readAt);
    });

    test('tercih varsayilani acik', () {
      expect(NotificationPref.fromJson({'kind': 'sign.signed'}).pushEnabled,
          isTrue);
      expect(
          NotificationPref.fromJson(
              {'kind': 'sign.signed', 'push_enabled': false}).pushEnabled,
          isFalse);
    });
  });

  group('DailyReport', () {
    test('API data alani ayrisir', () {
      final r = DailyReport.fromJson({
        'day': '2026-10-20',
        'rates': [
          {'currency': 'USD', 'rate': 41.25, 'date': '2026-10-19'},
          {'currency': 'EUR', 'rate': 47.8, 'date': '2026-10-19'},
        ],
        'visits_total': 7,
        'visits_done': 1,
        'visits': [
          {
            'id': 'v1',
            'time': '09:30',
            'customer': 'Acme',
            'user': 'Ayse',
            'done': true
          },
        ],
        'due_count': 2,
        'overdue_count': 1,
        'due_amount': 1250,
        'payments': [
          {
            'order_id': 'o1',
            'code': 'ORD-1',
            'customer': 'Acme',
            'due_date': '2026-10-15',
            'amount': 750,
            'overdue': true
          },
          {
            'order_id': 'o1',
            'code': 'ORD-1',
            'customer': 'Acme',
            'due_date': '2026-10-20',
            'amount': 500,
            'overdue': false
          },
        ],
      });
      expect(r.day, DateTime(2026, 10, 20));
      expect(r.rates.map((x) => x.currency), ['USD', 'EUR']);
      expect(r.rates.first.rate, 41.25);
      expect(r.visits.single.done, isTrue);
      expect(r.moreVisits, isTrue); // 7 planli, 1 listede
      expect(r.dueAmount, 1250);
      expect(r.payments.first.overdue, isTrue);
      expect(r.morePayments, isFalse);
    });

    test('bos/eksik data cokmez', () {
      final r = DailyReport.fromJson(const {});
      expect(r.day, isNull);
      expect(r.rates, isEmpty);
      expect(r.visitsTotal, 0);
      expect(r.payments, isEmpty);
      expect(r.moreVisits, isFalse);
      expect(r.checks, isEmpty);
      expect(r.promises, isEmpty);
      expect(r.checksDueCount, 0);
      expect(r.moreChecks, isFalse);
    });

    test('cek/senet ve odeme sozu alanlari ayrisir', () {
      final r = DailyReport.fromJson({
        'day': '2026-10-30',
        'checks_due_count': 3,
        'checks_due_amount': 4500.5,
        'checks': [
          {
            'id': 'c1',
            'kind': 'promissory_note',
            'no': 'S-1',
            'customer': 'Acme',
            'due_date': '2026-10-30',
            'amount': 1500,
            'status': 'deposited'
          },
        ],
        'promises': [
          {
            'customer_id': 'cu1',
            'customer': 'Acme',
            'date': '2026-10-28',
            'amount': 2000,
            'user': 'Ayse',
            'late': true
          },
        ],
      });
      expect(r.checksDueCount, 3);
      expect(r.checksDueAmount, 4500.5);
      expect(r.moreChecks, isTrue);
      final c = r.checks.single;
      expect([c.id, c.kind, c.no, c.status],
          ['c1', 'promissory_note', 'S-1', 'deposited']);
      expect(c.dueDate, DateTime(2026, 10, 30));
      final pr = r.promises.single;
      expect(pr.customerId, 'cu1');
      expect(pr.late, isTrue);
      expect(pr.amount, 2000);
      expect(pr.date, DateTime(2026, 10, 28));
    });
  });

  test('credits.low -> hak paketi sayfasi', () {
    final t = notificationTargetFromData(
        {'target_type': 'credits', 'notification_id': 'n1'});
    expect(t, const NotificationTarget('credits', ''));
    expect(notificationLocation(t), '/home/credits');
  });
}
