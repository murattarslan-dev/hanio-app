import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/privacy_notice_view.dart';
import 'presentation/public_sign_page.dart';

// Teklif imza sureci. Siparisler modulu onay panelini ve durum kartini bu
// yuzeyden kullanir; modulun ic dosyalarini DOGRUDAN import etmez.
export 'presentation/approval_sheet.dart'
    show showApprovalSheet, signingRevision;
export 'data/signed_documents.dart' show SignedPdf;
export 'presentation/signature_status_card.dart' show SignatureStatusCard;

/// Imza modulunun disa actigi TEK yuzey.
/// Musterinin maildeki linki: `<web>/imza/<token>` — oturum gerektirmez, kabuk
/// ve giris/onboarding yonlendirmesinin DISINDA ust seviye rotadir.
class SigningRoutes {
  SigningRoutes._();
  static const prefix = '/imza/';
  static String sign(String token) => '$prefix$token';

  /// Sirketin KVKK aydinlatma metni (imza maili ve teklif PDF'indeki baglanti).
  static const noticePrefix = '/kvkk/';
  static String notice(String companyId) => '$noticePrefix$companyId';

  /// Konum herkese acik bir sayfa mi (imza ya da aydinlatma metni;
  /// yonlendirme muafiyeti icin).
  static bool isPublic(String location) =>
      location.startsWith(prefix) || location.startsWith(noticePrefix);
}

/// Ust seviye (kabuk disi) rota.
List<RouteBase> signingRoutes() => [
      GoRoute(
        path: '/imza/:token',
        pageBuilder: (_, s) => fadePage(
            s, PublicSignPage(token: s.pathParameters['token']!),
            key: 'imza-${s.pathParameters['token']}'),
      ),
      GoRoute(
        path: '/kvkk/:companyId',
        pageBuilder: (_, s) => fadePage(s,
            PublicPrivacyNoticePage(companyId: s.pathParameters['companyId']!),
            key: 'kvkk-${s.pathParameters['companyId']}'),
      ),
    ];
