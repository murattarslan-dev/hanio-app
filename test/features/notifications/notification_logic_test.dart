import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/push/push_service.dart';
import 'package:hanio_app/features/notifications/data/notification_item.dart';
import 'package:hanio_app/features/notifications/logic/notification_labels.dart';
import 'package:hanio_app/features/notifications/logic/notification_target.dart';
import 'package:hanio_app/features/notifications/notifications_module.dart';
import 'package:hanio_app/features/orders/orders_module.dart';

void main() {
  group('bildirim hedefi', () {
    test('siparis hedefi teklif detayina gider', () {
      final t = notificationTargetFromData({'target_type': 'order', 'target_id': 'o1', 'kind': 'sign.signed'});
      expect(t, const NotificationTarget('order', 'o1'));
      expect(notificationLocation(t), OrderRoutes.detail('o1'));
    });

    test('eksik id ya da tur hedefsizdir, kutu acilir', () {
      expect(notificationTargetFromData({'target_type': 'order'}), isNull);
      expect(notificationTargetFromData({'target_id': 'o1'}), isNull);
      expect(notificationTargetFrom(' ', 'o1'), isNull);
      expect(notificationLocation(null), NotificationRoutes.list);
    });

    test('bilinmeyen tur kutuyu acar', () {
      expect(notificationLocation(const NotificationTarget('stock', 's1')), NotificationRoutes.list);
    });

    test('web push linki ile ayni adres (API webLink)', () {
      expect(OrderRoutes.detail('abc'), '/home/m/orders/abc');
      expect(NotificationRoutes.list, '/home/notifications');
    });
  });

  group('push data', () {
    test('degerler stringe cevrilir, bos/null atilir', () {
      expect(pushDataOf({'target_type': 'order', 'n': 3, 'bos': '', 'yok': null}), {'target_type': 'order', 'n': '3'});
    });
  });

  group('etiketler', () {
    final now = DateTime(2026, 10, 20, 12, 0);

    test('zaman etiketi', () {
      expect(notificationTimeLabel(now.subtract(const Duration(seconds: 20)), now), 'Az önce');
      expect(notificationTimeLabel(now.subtract(const Duration(minutes: 5)), now), '5 dk önce');
      expect(notificationTimeLabel(DateTime(2026, 10, 20, 9, 0), now), '3 sa önce');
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
      expect(NotificationPref.fromJson({'kind': 'sign.signed'}).pushEnabled, isTrue);
      expect(NotificationPref.fromJson({'kind': 'sign.signed', 'push_enabled': false}).pushEnabled, isFalse);
    });
  });
}
