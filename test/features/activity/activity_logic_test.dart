import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/activity/logic/activity_filter.dart';
import 'package:hanio_app/features/activity/logic/activity_labels.dart';
import 'package:hanio_app/features/activity/logic/lifecycle_plan.dart';

void main() {
  group('ActivityFilter', () {
    test('sorgu: bos filtre yalniz sayfalama birakir', () {
      expect(const ActivityFilter().toQuery(), isEmpty);
      expect(const ActivityFilter().isFiltered, isFalse);
    });

    test('sorgu: moduller sirali, tarih ve partner', () {
      const f = ActivityFilter(
        modules: {'payment', 'order'},
        state: 'cancelled',
        query: '  SIP-1 ',
        userId: 'u1',
        customerId: 'c1',
        dateFrom: '2026-12-01',
        dateTo: '2026-12-31',
      );
      expect(f.toQuery(), {
        'module': 'order,payment',
        'state': 'cancelled',
        'q': 'SIP-1',
        'user_id': 'u1',
        'customer_id': 'c1',
        'date_from': '2026-12-01',
        'date_to': '2026-12-31',
      });
      expect(f.panelCount, 4);
      expect(f.isFiltered, isTrue);
    });

    test('copyWith null ile alan temizlenir', () {
      const f = ActivityFilter(customerId: 'c1', customerName: 'Acme');
      final g = f.copyWith(customerId: null, customerName: null);
      expect(g.customerId, isNull);
      expect(g.customerName, isNull);
      expect(f.copyWith(state: 'active').customerId, 'c1');
    });

    test('ters tarih araligi', () {
      expect(
          const ActivityFilter(dateFrom: '2026-12-10', dateTo: '2026-12-01')
              .dateRangeInvalid,
          isTrue);
      expect(const ActivityFilter(dateFrom: '2026-12-01').dateRangeInvalid,
          isFalse);
    });
  });

  test('her modulun bir detay hedefi var', () {
    for (final m in kActivityModules) {
      expect(activityTarget(m), isNot(ActivityTarget.none), reason: m);
    }
    expect(activityTarget('nope'), ActivityTarget.none);
    expect(activityTarget('transfer'), ActivityTarget.cashAccounts);
  });

  test('satir eylemleri yalniz owner', () {
    final row = {
      'can_cancel': true,
      'can_reactivate': false,
      'can_delete': false
    };
    expect(ActivityActions.of(row, owner: false).any, isFalse);
    final a = ActivityActions.of(row, owner: true);
    expect(a.cancel, isTrue);
    expect(a.delete, isFalse);
    expect(detailActions(owner: true, status: 'cancelled').delete, isTrue);
    expect(detailActions(owner: true, status: 'confirmed').any, isFalse);
    expect(detailActions(owner: false, status: 'cancelled').any, isFalse);
  });

  test('etiketler', () {
    expect(activityKindLabel('order', 'quote'), 'Satış teklifi');
    expect(activityKindLabel('order', 'purchase'), 'Alış siparişi');
    expect(activityKindLabel('payment', 'out:payroll'), 'Maaş');
    expect(activityKindLabel('payment', 'in'), 'Tahsilat');
    expect(activityKindLabel('payment', 'out'), 'Ödeme');
    expect(activityKindLabel('return', 'return:purchase'), 'Alış iadesi');
    expect(activityKindLabel('return', 'exchange:sale'), 'Değişim');
    expect(activityKindLabel('receipt', 'receipt'), 'Stok girişi');
    expect(activityStatusLabel('order', 'cancelled'), 'İptal');
    expect(activityStatusLabel('partner', 'passive'), 'Pasif');
    expect(activityActionLabel(LifeAction.delete), 'Kalıcı olarak sil');
    for (final m in kActivityModules) {
      expect(activityModuleLabel(m), isNot(m), reason: m);
    }
  });

  group('LifePlan', () {
    test('zincir, etkiler, notlar ve istege bagli kayitlar', () {
      final p = LifePlan.fromJson({
        'action': 'reactivate',
        'allowed': true,
        'effects': [
          {'kind': 'credit', 'message': '1 teklif hakki yeniden harcanir'},
          {
            'kind': 'reactivate',
            'message': 'IAD-0001 iade/degisim kaydi da yeniden aktif edilir',
            'ref': {'module': 'return', 'id': 'r1', 'code': 'IAD-0001'}
          },
        ],
        'blockers': [],
        'notes': [
          {'code': 'signature_links', 'message': 'imza linkleri acilmaz'}
        ],
        'optional': [
          {'module': 'return', 'id': 'r1', 'code': 'IAD-0001'}
        ],
      });
      expect(p.allowed, isTrue);
      expect(p.chain.single.refCode, 'IAD-0001');
      expect(p.sideEffects.single.code, 'credit');
      expect(p.notes.single.code, 'signature_links');
      expect(p.optional.single.label, 'IAD-0001');
    });

    test('engel varsa izin yok', () {
      final p = LifePlan.fromJson({
        'action': 'reactivate',
        'allowed': false,
        'blockers': [
          {
            'code': 'insufficient_stock',
            'message': 'Vida: Merkez deposunda 12 adet var, 20 gerekiyor'
          }
        ],
      });
      expect(p.allowed, isFalse);
      expect(p.blockers.single.message, contains('12 adet var, 20 gerekiyor'));
      expect(p.effects, isEmpty);
    });

    test('API action_blocked hatasi gerekcelere cevrilir', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/activity/order/o1/reactivate'),
        response: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 400,
          data: {
            'success': false,
            'error': {
              'code': 'action_blocked',
              'message': 'teklif hakkiniz kalmadi',
              'details': {
                'blockers': [
                  {'code': 'no_credits', 'message': 'teklif hakkiniz kalmadi'}
                ]
              }
            }
          },
        ),
      );
      final b = LifeBlockedException.fromDio(e);
      expect(b, isNotNull);
      expect(b!.reasons.single.code, 'no_credits');
      final other = DioException(
          requestOptions: RequestOptions(path: '/x'),
          response: Response(
              requestOptions: RequestOptions(path: '/x'),
              statusCode: 400,
              data: {
                'error': {'code': 'bad_request', 'message': 'x'}
              }));
      expect(LifeBlockedException.fromDio(other), isNull);
    });
  });
}
