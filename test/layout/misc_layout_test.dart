import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/auth/presentation/pages/invite_page.dart';
import 'package:hanio_app/features/auth/presentation/pages/login_page.dart';
import 'package:hanio_app/features/auth/presentation/pages/otp_page.dart';
import 'package:hanio_app/features/dashboard/presentation/pages/home_page.dart';
import 'package:hanio_app/features/notifications/presentation/notifications_page.dart';
import 'package:hanio_app/features/settings/data/credit_store.dart';
import 'package:hanio_app/features/settings/logic/credit_packages.dart';
import 'package:hanio_app/features/settings/presentation/credits_page.dart';
import 'package:hanio_app/features/settings/presentation/settings_page.dart';
import 'package:hanio_app/features/signing/presentation/public_sign_page.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../features/dashboard/kpi_sample_data.dart';
import 'fake_api.dart';
import 'fixtures.dart';
import 'layout_matrix.dart';

String _ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Ana sayfa: KPI metrikleri test ornek verisinden, varsayilan duzen.
FakeApi _dashboardApi() {
  final today = _ymd(DateTime.now());
  return FakeApi().onWith('/dashboard/metrics', (o) {
    final keys = '${o.queryParameters['keys'] ?? ''}'.split(',');
    return {
      'metrics': {
        for (final k in keys)
          if (kSampleMetrics.containsKey(k)) k: kSampleMetrics[k],
      }
    };
  }).on('/dashboard/layout', {'items': null}).on('/exchange-rates/latest', [
    {'currency': 'USD', 'quote_currency': 'TRY', 'rate': 41.2345},
    {'currency': 'EUR', 'quote_currency': 'TRY', 'rate': 47.8912},
  ]).on('/calendar', {
    'overdue': {'count': 12, 'amount_try': kAmount},
    'events': [
      for (final t in ['visit', 'receivable', 'check', 'task'])
        {
          'type': t,
          'date': today,
          'time': '09:30',
          if (t == 'visit') 'end_time': '09:45',
          if (t == 'task') ...{'end_time': '08:00', 'end_date': '2099-12-31'},
          'title': kLongName,
          'subtitle': 'ORD-2026-0000042 · 12. taksit',
          'amount': kAmount,
          'currency': 'TRY',
          'amount_try': kAmount,
          'status': 'open',
          'ref_type': 'order',
          'ref_id': 'o1',
        }
    ],
  }).on('/notifications/unread-count', {'count': 12});
}

FakeApi _settingsApi() => FakeApi().on('/auth/me', {
      'user': {
        'id': 'u1',
        'name': kLongUser,
        'first_name': 'Ayşe Nur',
        'last_name': 'Karaosmanoğlu Büyükşehirli',
        'email': kLongEmail,
        'role': 'owner',
        'phone': '0500 000 00 00',
        'title': 'Genel müdür ve kurucu ortak',
      },
      'company': {
        'id': 'co1',
        'name': kLongName,
        'email': kLongEmail,
        'tax_office': 'Kahramanmaraş Vergi Dairesi Müdürlüğü',
        'tax_number': '1234567890',
        'address': 'Yenişehir Mahallesi Atatürk Bulvarı No: 123/45 ' * 2,
      },
      'credits': 12345,
      'has_signature': false,
    }).on('/auth/me/signature', {'signature': null}).on('/companies/users', [
      {'id': 'u1', 'name': kLongUser, 'email': kLongEmail, 'role': 'owner'}
    ]).on('/companies/invitations', []).on('/credits/history', []);

FakeApi _notificationsApi() => FakeApi().on('/notifications', [
      for (final k in [
        'sign.signed',
        'sign.declined',
        'report.daily',
        'collection.reminder',
        'tax.vat'
      ])
        {
          'id': 'n-$k',
          'kind': k,
          'title': '$kLongName teklifi imzaladı',
          'body': 'ORD-2026-0000042 numaralı teklif ${'müşteri tarafından '
              'imzalandı ve onaylandı. ' * 3}',
          'target_type': 'order',
          'target_id': 'o1',
          'read_at': k == 'report.daily' ? kDate : null,
          'created_at': kDate,
        }
    ], meta: {
      'total': 5,
      'page': 1,
      'limit': 20,
      'unread_count': 4
    }).on('/notifications/unread-count', {'count': 4});

const _token = 'a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718';

FakeApi _signApi({String status = 'pending'}) =>
    FakeApi().on('/public/sign/$_token', {
      'id': 'sr1',
      'status': status,
      'method': 'link',
      'sender_name': kLongUser,
      'sender_title': 'Satış ve pazarlama müdürü',
      'sent_at': kDate,
      'signer_name': kLongUser,
      'signed_at': status == 'signed' ? kDate : null,
      'document_hash':
          'e18bc3968e0c25eb4925188cfa3447ccd50be785f2dc014323aaf36b4cb2bd1d',
      'document': {
        'company': {
          'id': '11111111-2222-3333-4444-555555555555',
          'name': kLongName,
          'email': kLongEmail,
          'phone': '0500 000 00 00',
          'address': 'Yenişehir Mahallesi Atatürk Bulvarı No: 123/45 ' * 2,
          'tax_office': 'Kahramanmaraş Vergi Dairesi Müdürlüğü',
          'tax_number': '1234567890',
        },
        'customer': {
          'name': kLongName,
          'email': kLongEmail,
          'address': 'Onikişubat / Kahramanmaraş ' * 3,
          'tax_office': 'Kahramanmaraş Vergi Dairesi Müdürlüğü',
          'tax_number': '9876543210',
        },
        'contact': {'name': kLongUser, 'email': kLongEmail},
        'sender': {'name': kLongUser, 'email': kLongEmail},
        'prepared_by': kLongUser,
        'order': {
          'code': 'ORD-2026-0000042',
          'order_date': kDate,
          'currency': 'USD',
          'fx_rate_to_try': 41.2345,
          'subtotal': kAmount,
          'tax_total': kAmount / 5,
          'grand_total': kAmount * 1.2,
          'notes': 'Teslimat hafta içi yapılacaktır. ' * 4,
          'items': [
            for (var i = 0; i < 4; i++)
              {
                'name_snapshot': kLongProduct,
                'quantity': 120 + i,
                'unit_price': 2345.67,
                'discount': 1200,
                'discount_qty': 3,
                'tax_rate': 20,
                'line_total': kAmount / 4,
                'sort_order': i,
              }
          ],
          'installments': [
            for (var i = 1; i <= 4; i++)
              {'seq': i, 'due_date': kDate, 'amount': kAmount / 4}
          ],
        },
        'contract': {
          'name': 'Satış sözleşmesi',
          'body': 'Madde 1. Taraflar ve konu. ${'Uzun sözleşme metni. ' * 40}',
        },
      },
    });

/// Teklif hakki sayfasi: Android'de satin alinabilir paketler (Play hazir).
class _LayoutStore implements CreditStore {
  @override
  Stream<List<StorePurchase>> get purchases => const Stream.empty();
  @override
  Future<bool> available() async => true;
  @override
  Future<Map<String, StorePrice>> prices(Set<String> ids) async => {};
  @override
  Future<bool> buy(String productId, String accountId) async => true;
  @override
  Future<void> complete(StorePurchase p) async {}
  @override
  Future<void> restore() async {}
}

FakeApi _creditsApi() => FakeApi().on('/auth/me', {
      'user': {'id': 'u1', 'name': kLongUser, 'role': 'owner'},
      'company': {'id': 'c1', 'name': kLongName},
      'credits': 1234,
    }).on('/credits/packages', {
      'packages': [
        for (final (id, n, price) in [
          ('credits_50', 50, 199.99),
          ('credits_200', 200, 499.99),
          ('credits_500', 500, 999.99),
          ('credits_1500', 1500, 2499.99),
        ])
          {
            'product_id': id,
            'credits': n,
            'price': price,
            'currency': 'TRY',
            'highlight': n == 200,
          }
      ],
      'billing_enabled': true,
      'can_purchase': true,
      'store_url': 'https://play.google.com/store/apps/details?id=x',
    });

void main() {
  // HATA (lib/features/calendar/presentation/widgets/calendar_week_card.dart:73):
  // "ÖNÜMÜZDEKİ 7 GÜN" basligi 320 px + 1.3'te tasiyordu; artik esnek.
  layoutMatrix('ana sayfa (dashboard)', () => const HomePage(),
      api: _dashboardApi, expectText: 'Ciro');

  group('ayarlar', () {
    setUp(() => PackageInfo.setMockInitialValues(
        appName: 'Hanio',
        packageName: 'com.murattarslan.hanio',
        version: '0.1.7',
        buildNumber: '123',
        buildSignature: ''));
    layoutMatrix('ayarlar', () => const SettingsPage(),
        api: _settingsApi, hub: false, expectText: kLongUser);
  });

  layoutMatrix('teklif hakki (Android)',
      () => CreditsPage(store: _LayoutStore(), isWeb: false, isAndroid: true),
      api: _creditsApi, expectText: '1500 hak');
  layoutMatrix('teklif hakki (web)',
      () => const CreditsPage(isWeb: true, isAndroid: false),
      api: _creditsApi, expectText: "Google Play'de aç");

  layoutMatrix('bildirimler', () => const NotificationsPage(),
      api: _notificationsApi, expectText: 'ORD-2026-0000042');

  // Oturumsuz sayfalar kabugun disinda (appbar/hub yok).
  layoutMatrix('giris', () => const LoginPage(), shell: false);
  layoutMatrix('dogrulama kodu (OTP)', () => const OtpPage(email: kLongEmail),
      shell: false, expectText: kLongEmail);
  layoutMatrix('davet koduyla giris', () => const InvitePage(email: kLongEmail),
      shell: false);
  layoutMatrix(
      'imza sayfasi (bekliyor)', () => const PublicSignPage(token: _token),
      api: _signApi, shell: false, expectText: 'ORD-2026-0000042');
  layoutMatrix(
      'imza sayfasi (imzalandi)', () => const PublicSignPage(token: _token),
      api: () => _signApi(status: 'signed'),
      shell: false,
      expectText: 'ORD-2026-0000042');
}
