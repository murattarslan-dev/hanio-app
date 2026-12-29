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
import 'presentation/payment_insights_page.dart';
import 'presentation/widgets/forecast_sheet.dart';
import 'data/payment_repository.dart';
import 'logic/payment_filter.dart';

// Asistan kartlari: yontem adlari.
export 'logic/payment_rules.dart' show paymentMethodNames;

/// Tahsilat modulunun disa actigi TEK yuzey (kasalar dahil).
class PaymentRoutes {
  PaymentRoutes._();
  static const list = '/home/m/payments';

  /// Liste, filtreli: gider turu (expense|payroll|tax|any), kategori, personel,
  /// vergi turu + donem ("2026-10"). KPI ekranindaki satirlardan kayitlara gider.
  static String listFiltered(
      {String? direction,
      String? kind,
      String? category,
      String? employeeId,
      String? employeeName,
      String? taxType,
      String? period}) {
    final q = {
      if (direction != null) 'direction': direction,
      if (kind != null) 'kind': kind,
      if (category != null) 'category': category,
      if (employeeId != null) 'employee': employeeId,
      if (employeeName != null) 'employee_name': employeeName,
      if (taxType != null) 'tax': taxType,
      if (period != null) 'period': period,
    };
    return Uri(path: list, queryParameters: q.isEmpty ? null : q).toString();
  }

  static const create = '/home/m/payments/new';
  static String detail(String id) => '/home/m/payments/$id';
  static const cashAccounts = '/home/m/payments/cash-accounts';
  static String cashAccountDetail(String id) =>
      '/home/m/payments/cash-accounts/$id';
  static const checks = '/home/m/payments/checks';

  /// Durum filtreli cek/senet listesi (`checkFilterChips` degeri; ornek
  /// karsiliksiz: `bouncedChecks`). '' = tumu.
  static String checksWithStatus(String status) =>
      Uri(path: checks, queryParameters: {'status': status}).toString();

  /// Karsiliksiz (karsiliksiz + kisiye iade edilmis) cek/senet filtresi.
  static const bouncedChecks = 'bounced,returned';
  static String checkDetail(String id) => '/home/m/payments/checks/$id';

  /// Tahsilat takibi: vadesi gelen/gecen alacaklar, odeme sozleri.
  static const collections = '/home/m/payments/collections';

  /// Bos gider formu (odeme + "Gider" turu secili).
  static const createExpense =
      '/home/m/payments/new?direction=out&kind=expense';

  /// Gelir / gider KPI'lari: nereye harcandi, nereden geldi, maas, vergi/SGK.
  static const insights = '/home/m/payments/insights';
  static String insightsFor(String accountId) =>
      Uri(path: insights, queryParameters: {'account': accountId}).toString();

  /// Portfoydeki cek/senedi tedarikciye vermek icin dolu odeme formu.
  static String endorse(String checkId) =>
      '/home/m/payments/new?endorse=$checkId';

  /// On doldurulmus form: cari ve/veya siparis (taksitleri secili gelir).
  /// [direction]: in (tahsilat) | out (odeme).
  /// [kind]: partner | income | expense | payroll | tax; vergi/SGK odemesinde
  /// [taxType], [period] ("2026-10") ve [amount] dolu gelir.
  static String createFor(
      {String? customerId,
      String? orderId,
      String? direction,
      String? kind,
      String? taxType,
      String? period,
      double? amount,
      String? category,
      double? vatRate,
      double? withholdingRate}) {
    final q = {
      if (customerId != null) 'customer': customerId,
      if (orderId != null) 'order': orderId,
      if (direction != null) 'direction': direction,
      if (kind != null) 'kind': kind,
      if (taxType != null) 'tax': taxType,
      if (period != null) 'period': period,
      if (amount != null) 'amount': amount.toStringAsFixed(2),
      if (category != null) 'category': category,
      if (vatRate != null) 'vat': numParam(vatRate),
      if (withholdingRate != null) 'wh': numParam(withholdingRate),
    };
    return Uri(path: create, queryParameters: q.isEmpty ? null : q).toString();
  }
}

/// Sorgu parametresi icin kisa sayi: 20 -> "20", 12.5 -> "12.5".
String numParam(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// Tahsilati / odemeyi iptal eder (asistan kartindaki "Geri al").
Future<void> cancelPaymentRecord(String id) => PaymentRepository().cancel(id);

List<RouteBase> paymentRoutes() => [
      GoRoute(
        path: 'm/payments',
        pageBuilder: (_, s) => fadePage(
            s,
            PaymentsListPage(
                initialFilter: PaymentFilter.fromQuery(s.uri.queryParameters)),
            key: s.uri.query.isEmpty
                ? 'm-payments'
                : 'm-payments-${s.uri.query}'),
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
                    kind: q['kind'],
                    taxType: q['tax'],
                    period: q['period'],
                    amount: double.tryParse(q['amount'] ?? ''),
                    category: q['category'],
                    vatRate: double.tryParse(q['vat'] ?? ''),
                    withholdingRate: double.tryParse(q['wh'] ?? ''),
                  ),
                  key: 'payment-new-${s.uri.query}');
            },
          ),
          // Gelir / gider KPI'lari: ':id'den once.
          GoRoute(
            path: 'insights',
            pageBuilder: (_, s) => fadePage(
                s,
                PaymentInsightsPage(
                    accountId: s.uri.queryParameters['account']),
                key: 'pay-insights-${s.uri.query}'),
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
            pageBuilder: (_, s) {
              final st = s.uri.queryParameters['status'];
              return fadePage(s, ChecksPage(status: st),
                  key: st == null ? 'checks' : 'checks-$st');
            },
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

  /// Bulunulan ekranin (or. asistan sohbeti) ustune acar; geri oraya doner.
  Future<void> pushPaymentDetail(String id) =>
      push<void>(PaymentRoutes.detail(id));
  void goNewPayment() => go(PaymentRoutes.create);

  /// Form (await'li). Cari/siparis verilirse form onlarla dolu acilir.
  Future<bool?> pushNewPayment(
          {String? customerId,
          String? orderId,
          String? direction,
          String? kind,
          String? taxType,
          String? period,
          double? amount,
          String? category,
          double? vatRate,
          double? withholdingRate}) =>
      push<bool>(PaymentRoutes.createFor(
          customerId: customerId,
          orderId: orderId,
          direction: direction,
          kind: kind,
          taxType: taxType,
          period: period,
          amount: amount,
          category: category,
          vatRate: vatRate,
          withholdingRate: withholdingRate));

  /// Filtreli kayit listesi (bkz. [PaymentRoutes.listFiltered]).
  void goPaymentsFiltered(
          {String? direction,
          String? kind,
          String? category,
          String? employeeId,
          String? employeeName,
          String? taxType,
          String? period}) =>
      go(PaymentRoutes.listFiltered(
          direction: direction,
          kind: kind,
          category: category,
          employeeId: employeeId,
          employeeName: employeeName,
          taxType: taxType,
          period: period));

  /// Tahmin satiri (GET /payments/forecast item ya da takvim olayinin
  /// `forecast` nesnesi): "Gerceklesti, kaydet" / "Duzenli degil, gizle".
  /// Kayit girildi ya da tahmin gizlendiyse true (cagiran yeniler).
  /// [onRestored]: gizleme "Geri al" ile geri alininca (listeyi yenile).
  Future<bool> openForecast(Map<String, dynamic> json,
          {VoidCallback? onRestored}) =>
      showForecastSheet(this, json, onRestored: onRestored);
  void goPaymentInsights({String? accountId}) => go(accountId == null
      ? PaymentRoutes.insights
      : PaymentRoutes.insightsFor(accountId));
  void goCollections() => go(PaymentRoutes.collections);
  void goCashAccounts() => go(PaymentRoutes.cashAccounts);
  void goCashAccountDetail(String id) =>
      go(PaymentRoutes.cashAccountDetail(id));

  /// [status] verilirse liste o durum filtresiyle acilir
  /// (ornek `PaymentRoutes.bouncedChecks`).
  void goChecks({String? status}) => go(status == null
      ? PaymentRoutes.checks
      : PaymentRoutes.checksWithStatus(status));
  void goCheckDetail(String id) => go(PaymentRoutes.checkDetail(id));
  void goEndorseCheck(String checkId) => go(PaymentRoutes.endorse(checkId));
}
