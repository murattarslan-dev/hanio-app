import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/payments_list_page.dart';
import 'presentation/payment_detail_page.dart';
import 'presentation/payment_form_page.dart';
import 'presentation/cash_accounts_page.dart';
import 'presentation/cash_account_detail_page.dart';
import 'presentation/check_detail_page.dart';
import 'presentation/checks_page.dart';
import 'presentation/collections_page.dart';

/// Tahsilat modulunun disa actigi TEK yuzey (kasalar dahil).
class PaymentRoutes {
  PaymentRoutes._();
  static const list = '/home/m/payments';
  static const create = '/home/m/payments/new';
  static String detail(String id) => '/home/m/payments/$id';
  static const cashAccounts = '/home/m/payments/cash-accounts';
  static String cashAccountDetail(String id) =>
      '/home/m/payments/cash-accounts/$id';
  static const checks = '/home/m/payments/checks';
  static String checkDetail(String id) => '/home/m/payments/checks/$id';

  /// Tahsilat takibi: vadesi gelen/gecen alacaklar, odeme sozleri.
  static const collections = '/home/m/payments/collections';

  /// Portfoydeki cek/senedi tedarikciye vermek icin dolu odeme formu.
  static String endorse(String checkId) =>
      '/home/m/payments/new?endorse=$checkId';

  /// On doldurulmus form: cari ve/veya siparis (taksitleri secili gelir).
  /// [direction]: in (tahsilat) | out (odeme).
  static String createFor(
      {String? customerId, String? orderId, String? direction}) {
    final q = {
      if (customerId != null) 'customer': customerId,
      if (orderId != null) 'order': orderId,
      if (direction != null) 'direction': direction,
    };
    return Uri(path: create, queryParameters: q.isEmpty ? null : q).toString();
  }
}

List<RouteBase> paymentRoutes() => [
      GoRoute(
        path: 'm/payments',
        pageBuilder: (_, s) =>
            fadePage(s, const PaymentsListPage(), key: 'm-payments'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) {
              final q = s.uri.queryParameters;
              return fadePage(
                  s,
                  PaymentFormPage(
                    endorseCheckId: q['endorse'],
                    customerId: q['customer'],
                    orderId: q['order'],
                    direction: q['direction'],
                  ),
                  key: 'payment-new-${s.uri.query}');
            },
          ),
          // Tahsilat takibi: ':id'den once.
          GoRoute(
            path: 'collections',
            pageBuilder: (_, s) =>
                fadePage(s, const CollectionsPage(), key: 'collections'),
          ),
          // Kasalar: tahsilat listesinin ALTINDA -> geri liste'ye doner.
          GoRoute(
            path: 'cash-accounts',
            pageBuilder: (_, s) =>
                fadePage(s, const CashAccountsPage(), key: 'cash-accounts'),
            routes: [
              // Hesap detayi: hareketler, komisyon ozeti, hesaba aktarim.
              GoRoute(
                path: ':id',
                pageBuilder: (_, s) => fadePage(
                    s, CashAccountDetailPage(id: s.pathParameters['id']!),
                    key: 'cash-account-${s.pathParameters['id']}'),
              ),
            ],
          ),
          // Cek/senet portfoyu: tahsilat listesinin ALTINDA (':id'den once).
          GoRoute(
            path: 'checks',
            pageBuilder: (_, s) =>
                fadePage(s, const ChecksPage(), key: 'checks'),
            routes: [
              GoRoute(
                path: ':id',
                pageBuilder: (_, s) => fadePage(
                    s, CheckDetailPage(id: s.pathParameters['id']!),
                    key: 'check-${s.pathParameters['id']}'),
              ),
            ],
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, PaymentDetailPage(id: s.pathParameters['id']!),
                key: 'payment-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension PaymentNav on BuildContext {
  void goPayments() => go(PaymentRoutes.list);
  void goPaymentDetail(String id) => go(PaymentRoutes.detail(id));
  void goNewPayment() => go(PaymentRoutes.create);

  /// Form (await'li). Cari/siparis verilirse form onlarla dolu acilir.
  Future<bool?> pushNewPayment(
          {String? customerId, String? orderId, String? direction}) =>
      push<bool>(PaymentRoutes.createFor(
          customerId: customerId, orderId: orderId, direction: direction));
  void goCollections() => go(PaymentRoutes.collections);
  void goCashAccounts() => go(PaymentRoutes.cashAccounts);
  void goCashAccountDetail(String id) =>
      go(PaymentRoutes.cashAccountDetail(id));
  void goChecks() => go(PaymentRoutes.checks);
  void goCheckDetail(String id) => go(PaymentRoutes.checkDetail(id));
  void goEndorseCheck(String checkId) => go(PaymentRoutes.endorse(checkId));
}
