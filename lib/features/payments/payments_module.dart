import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/payments_list_page.dart';
import 'presentation/payment_detail_page.dart';
import 'presentation/payment_form_page.dart';
import 'presentation/cash_accounts_page.dart';

/// Tahsilat modulunun disa actigi TEK yuzey (kasalar dahil).
class PaymentRoutes {
  PaymentRoutes._();
  static const list = '/home/m/payments';
  static const create = '/home/m/payments/new';
  static String detail(String id) => '/home/m/payments/$id';
  static const cashAccounts = '/home/m/payments/cash-accounts';
}

List<RouteBase> paymentRoutes() => [
      GoRoute(
        path: 'm/payments',
        pageBuilder: (_, s) => fadePage(s, const PaymentsListPage(), key: 'm-payments'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) => fadePage(s, const PaymentFormPage(), key: 'payment-new'),
          ),
          // Kasalar: tahsilat listesinin ALTINDA -> geri liste'ye doner.
          GoRoute(
            path: 'cash-accounts',
            pageBuilder: (_, s) => fadePage(s, const CashAccountsPage(), key: 'cash-accounts'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(s, PaymentDetailPage(id: s.pathParameters['id']!),
                key: 'payment-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension PaymentNav on BuildContext {
  void goPayments() => this.go(PaymentRoutes.list);
  void goPaymentDetail(String id) => this.go(PaymentRoutes.detail(id));
  void goNewPayment() => this.go(PaymentRoutes.create);
  Future<bool?> pushNewPayment() => this.push<bool>(PaymentRoutes.create);
  void goCashAccounts() => this.go(PaymentRoutes.cashAccounts);
}
