import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../config/module_registry.dart';
import '../../features/auth/logic/auth_cubit.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/otp_page.dart';
import '../../features/auth/presentation/pages/sessions_page.dart';
import '../../features/crud/presentation/crud_module_page.dart';
import '../../features/tasks/presentation/tasks_list_page.dart';
import '../../features/tasks/presentation/task_detail_page.dart';
import '../../features/partners/presentation/partners_list_page.dart';
import '../../features/partners/presentation/partner_detail_page.dart';
import '../../features/partners/presentation/partner_form_page.dart';
import '../../features/products/presentation/products_list_page.dart';
import '../../features/products/presentation/product_detail_page.dart';
import '../../features/products/presentation/product_form_page.dart';
import '../../features/leads/presentation/leads_list_page.dart';
import '../../features/leads/presentation/lead_detail_page.dart';
import '../../features/visits/presentation/visits_list_page.dart';
import '../../features/visits/presentation/visit_detail_page.dart';
import '../../features/survey/presentation/survey_questions_page.dart';
import '../../features/orders/presentation/orders_list_page.dart';
import '../../features/orders/presentation/order_detail_page.dart';
import '../../features/orders/presentation/order_form_page.dart';
import '../../features/payments/presentation/payments_list_page.dart';
import '../../features/payments/presentation/payment_detail_page.dart';
import '../../features/payments/presentation/payment_form_page.dart';
import '../../features/payments/presentation/cash_accounts_page.dart';
import '../../features/warehouses/presentation/warehouses_list_page.dart';
import '../../features/warehouses/presentation/warehouse_detail_page.dart';
import '../../features/stock/presentation/stock_movements_page.dart';
import '../../features/dashboard/presentation/pages/home_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/settings/presentation/legal_page.dart';
import '../../features/settings/presentation/team_page.dart';
import '../shell/app_shell.dart';

const _authPages = {'/login', '/register', '/otp'};

GoRouter createRouter(AuthCubit authCubit) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _GoRouterRefreshStream(authCubit.stream),
    redirect: (context, state) {
      final status = authCubit.state.status;
      final loc = state.matchedLocation;

      if (status == AuthStatus.unknown) {
        return loc == '/splash' ? null : '/splash';
      }
      if (status == AuthStatus.unauthenticated) {
        return _authPages.contains(loc) ? null : '/login';
      }
      if (loc == '/splash' || _authPages.contains(loc)) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (_, s) => _fade(s, const SplashPage())),
      GoRoute(path: '/login', pageBuilder: (_, s) => _fade(s, const LoginPage())),
      GoRoute(path: '/register', pageBuilder: (_, s) => _fade(s, const RegisterPage())),
      GoRoute(
        path: '/otp',
        pageBuilder: (_, s) => _fade(s, OtpPage(email: (s.extra as String?) ?? '')),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/home', pageBuilder: (_, s) => _fade(s, const HomePage())),
          GoRoute(path: '/settings', pageBuilder: (_, s) => _fade(s, const SettingsPage(), pageKey: const ValueKey('settings'))),
          GoRoute(path: '/team', pageBuilder: (_, s) => _fade(s, const TeamPage(), pageKey: const ValueKey('team'))),
          GoRoute(
            path: '/legal/:doc',
            pageBuilder: (_, s) => _fade(s, LegalPage(doc: s.pathParameters['doc'] ?? 'privacy'),
                pageKey: ValueKey('legal-${s.pathParameters['doc']}')),
          ),
          GoRoute(path: '/sessions', pageBuilder: (_, s) => _fade(s, const SessionsPage())),
          // Gorevler: ozel (dedicated) ekranlar — generic /m/:key'den ONCE.
          GoRoute(
            path: '/m/tasks',
            pageBuilder: (_, s) => _fade(s, const TasksListPage(), pageKey: const ValueKey('m-tasks')),
          ),
          GoRoute(
            path: '/m/tasks/:id',
            pageBuilder: (_, s) => _fade(s, TaskDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('task-${s.pathParameters['id']}')),
          ),
          // Partnerler: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/customers',
            pageBuilder: (_, s) =>
                _fade(s, const PartnersListPage(), pageKey: const ValueKey('m-customers')),
          ),
          GoRoute(
            path: '/m/customers/new',
            pageBuilder: (_, s) =>
                _fade(s, const PartnerFormPage(), pageKey: const ValueKey('partner-new')),
          ),
          GoRoute(
            path: '/m/customers/:id/edit',
            pageBuilder: (_, s) => _fade(s, PartnerFormPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('partner-edit-${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/m/customers/:id',
            pageBuilder: (_, s) => _fade(s, PartnerDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('partner-${s.pathParameters['id']}')),
          ),
          // Urunler: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/products',
            pageBuilder: (_, s) =>
                _fade(s, const ProductsListPage(), pageKey: const ValueKey('m-products')),
          ),
          GoRoute(
            path: '/m/products/new',
            pageBuilder: (_, s) =>
                _fade(s, const ProductFormPage(), pageKey: const ValueKey('product-new')),
          ),
          GoRoute(
            path: '/m/products/:id/edit',
            pageBuilder: (_, s) => _fade(s, ProductFormPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('product-edit-${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/m/products/:id',
            pageBuilder: (_, s) => _fade(s, ProductDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('product-${s.pathParameters['id']}')),
          ),
          // Adaylar: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/leads',
            pageBuilder: (_, s) =>
                _fade(s, const LeadsListPage(), pageKey: const ValueKey('m-leads')),
          ),
          GoRoute(
            path: '/m/leads/:id',
            pageBuilder: (_, s) => _fade(s, LeadDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('lead-${s.pathParameters['id']}')),
          ),
          // Ziyaretler: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/visits',
            pageBuilder: (_, s) =>
                _fade(s, const VisitsListPage(), pageKey: const ValueKey('m-visits')),
          ),
          GoRoute(
            path: '/m/visits/:id',
            pageBuilder: (_, s) => _fade(s, VisitDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('visit-${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/survey-questions',
            pageBuilder: (_, s) =>
                _fade(s, const SurveyQuestionsPage(), pageKey: const ValueKey('survey-questions')),
          ),
          // Depolar: ozel (dedicated) ekranlar
          // Siparisler: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/orders',
            pageBuilder: (_, s) =>
                _fade(s, const OrdersListPage(), pageKey: const ValueKey('m-orders')),
          ),
          GoRoute(
            path: '/m/orders/new',
            pageBuilder: (_, s) =>
                _fade(s, const OrderFormPage(), pageKey: const ValueKey('order-new')),
          ),
          GoRoute(
            path: '/m/orders/:id',
            pageBuilder: (_, s) => _fade(s, OrderDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('order-${s.pathParameters['id']}')),
          ),
          // Tahsilat: ozel (dedicated) ekranlar
          GoRoute(
            path: '/m/payments',
            pageBuilder: (_, s) =>
                _fade(s, const PaymentsListPage(), pageKey: const ValueKey('m-payments')),
          ),
          GoRoute(
            path: '/m/payments/new',
            pageBuilder: (_, s) =>
                _fade(s, const PaymentFormPage(), pageKey: const ValueKey('payment-new')),
          ),
          GoRoute(
            path: '/m/payments/:id',
            pageBuilder: (_, s) => _fade(s, PaymentDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('payment-${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/cash-accounts',
            pageBuilder: (_, s) =>
                _fade(s, const CashAccountsPage(), pageKey: const ValueKey('cash-accounts')),
          ),
          GoRoute(
            path: '/m/warehouses',
            pageBuilder: (_, s) =>
                _fade(s, const WarehousesListPage(), pageKey: const ValueKey('m-warehouses')),
          ),
          GoRoute(
            path: '/m/warehouses/:id',
            pageBuilder: (_, s) => _fade(s, WarehouseDetailPage(id: s.pathParameters['id']!),
                pageKey: ValueKey('warehouse-${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/stock-movements',
            pageBuilder: (_, s) {
              final wh = s.uri.queryParameters['warehouse_id'];
              return _fade(s, StockMovementsPage(warehouseId: wh),
                  pageKey: ValueKey('stock-movements-${wh ?? 'all'}'));
            },
          ),
          GoRoute(
            path: '/m/:key',
            pageBuilder: (_, s) {
              final key = s.pathParameters['key'] ?? '';
              final cfg = moduleByKey(key);
              final child = cfg == null
                  ? const _NotFound()
                  : CrudModulePage(key: ValueKey('m-$key'), config: cfg);
              // Her modul icin benzersiz page key -> gecişte sayfa+cubit yeniden kurulur.
              return _fade(s, child, pageKey: ValueKey('m-$key'));
            },
          ),
        ],
      ),
    ],
  );
}

CustomTransitionPage<void> _fade(GoRouterState state, Widget child, {LocalKey? pageKey}) {
  return CustomTransitionPage<void>(
    key: pageKey ?? state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Modul bulunamadi')));
  }
}

class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _sub = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
