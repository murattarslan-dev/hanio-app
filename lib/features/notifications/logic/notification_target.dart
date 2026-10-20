import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../orders/orders_module.dart';
import '../notifications_module.dart';

/// Bildirimin hedefi (API: target_type + target_id). Hem kutudan acilan kayit
/// hem dokunulan push ayni eslemeyi kullanir.
class NotificationTarget {
  const NotificationTarget(this.type, this.id);

  final String type; // order
  final String id;

  @override
  bool operator ==(Object other) => other is NotificationTarget && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);
}

/// Push `data`'sindan ya da kayittan hedef; eksik/bos ise null.
NotificationTarget? notificationTargetFrom(String? type, String? id) {
  final t = (type ?? '').trim();
  final i = (id ?? '').trim();
  if (t.isEmpty || i.isEmpty) return null;
  return NotificationTarget(t, i);
}

/// FCM `data` haritasindan hedef (degerler string gelir).
NotificationTarget? notificationTargetFromData(Map<String, dynamic> data) =>
    notificationTargetFrom(data['target_type']?.toString(), data['target_id']?.toString());

/// Hedefin uygulama ici adresi. Bilinmeyen tur ya da hedefsiz bildirim kutuyu acar.
/// Web push linki (API `webLink`) ayni adresleri uretir; ikisi uyumlu kalmali.
String notificationLocation(NotificationTarget? t) {
  switch (t?.type) {
    case 'order':
      return OrderRoutes.detail(t!.id);
    default:
      return NotificationRoutes.list;
  }
}

extension NotificationTargetNav on BuildContext {
  void openNotificationTarget(NotificationTarget? t) => go(notificationLocation(t));
}
