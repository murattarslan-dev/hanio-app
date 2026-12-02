import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../orders/orders_module.dart';
import '../../payments/payments_module.dart';
import '../../settings/settings_module.dart';
import '../data/notification_item.dart';
import '../notifications_module.dart';

/// Bildirimin hedefi (API: target_type + target_id). Hem kutudan acilan kayit
/// hem dokunulan push ayni eslemeyi kullanir.
class NotificationTarget {
  const NotificationTarget(this.type, this.id);

  final String
      type; // order | report (id = bildirimin kendi id'si) | collections, credits (id yok) | payment
  final String id;

  @override
  bool operator ==(Object other) =>
      other is NotificationTarget && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);
}

/// Kimligi olmayan (sayfa) hedefler: tahsilat hatirlatmasi -> tahsilat takibi.
const _pageTargets = {'collections', 'credits'};

/// Push `data`'sindan ya da kayittan hedef; eksik/bos ise null.
NotificationTarget? notificationTargetFrom(String? type, String? id) {
  final t = (type ?? '').trim();
  final i = (id ?? '').trim();
  if (t.isEmpty) return null;
  if (_pageTargets.contains(t)) return NotificationTarget(t, '');
  if (i.isEmpty) return null;
  return NotificationTarget(t, i);
}

/// Icerigi bildirim kaydinin kendisinde olan hedef turu (detay ekrani acilir).
const _selfTargets = {'report'};

/// FCM `data` haritasindan hedef (degerler string gelir). Rapor gibi hedeflerde
/// id `notification_id`'dir.
NotificationTarget? notificationTargetFromData(Map<String, dynamic> data) {
  final type = data['target_type']?.toString();
  final id =
      _selfTargets.contains(type) ? data['notification_id'] : data['target_id'];
  return notificationTargetFrom(type, id?.toString());
}

/// Kutudaki kaydin hedefi (push ile ayni kural).
NotificationTarget? notificationTargetOf(NotificationItem n) =>
    notificationTargetFrom(
        n.targetType, _selfTargets.contains(n.targetType) ? n.id : n.targetId);

/// Hedefin uygulama ici adresi. Bilinmeyen tur ya da hedefsiz bildirim kutuyu acar.
/// Web push linki (API `webLink`) ayni adresleri uretir; ikisi uyumlu kalmali.
String notificationLocation(NotificationTarget? t) {
  switch (t?.type) {
    case 'order':
      return OrderRoutes.detail(t!.id);
    case 'report':
      return NotificationRoutes.detail(t!.id);
    case 'collections':
      return PaymentRoutes.collections;
    case 'credits':
      // Hak azaliyor (credits.low): hak paketi sayfasi.
      return SettingsRoutes.credits;
    case 'payment':
      // Otomatik KDV taslagi: detayda "Odemeyi onayla".
      return PaymentRoutes.detail(t!.id);
    default:
      return NotificationRoutes.list;
  }
}

extension NotificationTargetNav on BuildContext {
  void openNotificationTarget(NotificationTarget? t) =>
      go(notificationLocation(t));
}
