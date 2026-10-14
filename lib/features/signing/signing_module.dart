import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/public_sign_page.dart';

// Teklif imza sureci. Siparisler modulu onay panelini ve durum kartini bu
// yuzeyden kullanir; modulun ic dosyalarini DOGRUDAN import etmez.
export 'presentation/approval_sheet.dart' show showApprovalSheet, signingRevision;
export 'presentation/signature_status_card.dart' show SignatureStatusCard;

/// Imza modulunun disa actigi TEK yuzey.
/// Musterinin maildeki linki: `<web>/imza/<token>` — oturum gerektirmez, kabuk
/// ve giris/onboarding yonlendirmesinin DISINDA ust seviye rotadir.
class SigningRoutes {
  SigningRoutes._();
  static const prefix = '/imza/';
  static String sign(String token) => '$prefix$token';

  /// Konum herkese acik imza sayfasi mi (yonlendirme muafiyeti icin).
  static bool isPublic(String location) => location.startsWith(prefix);
}

/// Ust seviye (kabuk disi) rota.
List<RouteBase> signingRoutes() => [
      GoRoute(
        path: '/imza/:token',
        pageBuilder: (_, s) => fadePage(s, PublicSignPage(token: s.pathParameters['token']!),
            key: 'imza-${s.pathParameters['token']}'),
      ),
    ];
