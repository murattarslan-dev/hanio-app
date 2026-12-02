import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/utils/format.dart';
import 'package:hanio_app/features/visits/logic/visit_rules.dart';

void main() {
  test('visitNameIdsToFetch: bilinen, bos ve tekrar edenler atlanir', () {
    expect(
        visitNameIdsToFetch(['a', '', 'b', 'a', 'c'], {'b': 'B'}), ['a', 'c']);
  });

  test('visitWhenText: giris yerel saatle, planli gun olarak', () {
    const iso = '2026-10-09T11:00:00Z';
    expect(visitWhenText({'check_in_at': iso}), dateTimeText(iso));
    expect(visitWhenText({'planned_at': '2026-10-09T00:00:00Z'}), '09.10.2026');
    expect(visitWhenText({}), '');
  });

  test('visitIsOpen', () {
    expect(visitIsOpen({}), isTrue);
    expect(visitIsOpen({'check_out_at': '2026-10-09T11:00:00Z'}), isFalse);
  });

  test('visitNamesFromRows: satirdaki customer_name kullanilir', () {
    final names = visitNamesFromRows([
      {'customer_id': 'a', 'customer_name': 'Ayşe Dental'},
      {'customer_id': 'b', 'customer_name': ''},
      {'customer_id': '', 'customer_name': 'X'},
    ], {
      'c': 'C'
    });
    expect(names, {'c': 'C', 'a': 'Ayşe Dental'});
    // Adi gelmeyen kayit icin yedek okuma yapilir.
    expect(visitNameIdsToFetch(['a', 'b'], names), ['b']);
  });

  test('visitPlanBody: saatsiz gun UTC gece yarisi, saatli yerelden UTC', () {
    final day = DateTime(2026, 12, 3);
    final noTime = visitPlanBody(day, null, (h: 11, m: 0));
    expect(noTime.plannedAt, '2026-12-03T00:00:00Z');
    expect(noTime.plannedEndAt, isNull);
    final timed = visitPlanBody(day, (h: 10, m: 0), (h: 11, m: 30));
    expect(
        timed.plannedAt, DateTime(2026, 12, 3, 10).toUtc().toIso8601String());
    expect(timed.plannedEndAt,
        DateTime(2026, 12, 3, 11, 30).toUtc().toIso8601String());
    expect(visitPlanBody(day, (h: 9, m: 0), null).plannedEndAt, isNull);
  });

  test('visitTimeIssue', () {
    expect(visitTimeIssue(null, null), isNull);
    expect(visitTimeIssue((h: 9, m: 0), null), isNull);
    expect(visitTimeIssue(null, (h: 9, m: 0)), VisitTimeIssue.endWithoutStart);
    expect(visitTimeIssue((h: 9, m: 0), (h: 9, m: 0)),
        VisitTimeIssue.endNotAfterStart);
    expect(visitTimeIssue((h: 9, m: 30), (h: 9, m: 0)),
        VisitTimeIssue.endNotAfterStart);
    expect(visitTimeIssue((h: 9, m: 0), (h: 10, m: 15)), isNull);
  });

  test('visitPlannedText: gun, saat, aralik ve gun asan aralik', () {
    String iso(DateTime d) => d.toUtc().toIso8601String();
    expect(visitPlannedText({}), '');
    expect(
        visitPlannedText({'planned_at': '2026-12-03T00:00:00Z'}), '03.12.2026');
    // Yerel 00:00 (form saatsiz kaydetti) de gun olarak.
    expect(visitPlannedText({'planned_at': iso(DateTime(2026, 12, 3))}),
        '03.12.2026');
    expect(visitPlannedText({'planned_at': iso(DateTime(2026, 12, 3, 10))}),
        '03.12.2026 10:00');
    expect(
        visitPlannedText({
          'planned_at': iso(DateTime(2026, 12, 3, 10)),
          'planned_end_at': iso(DateTime(2026, 12, 3, 11, 30)),
        }),
        '03.12.2026 10:00–11:30');
    expect(
        visitPlannedText({
          'planned_at': iso(DateTime(2026, 12, 3, 22)),
          'planned_end_at': iso(DateTime(2026, 12, 4, 1)),
        }),
        '03.12.2026 22:00 – 04.12.2026 01:00');
    // Listede giris yoksa planlanan aralik.
    expect(
        visitWhenText({
          'planned_at': iso(DateTime(2026, 12, 3, 10)),
          'planned_end_at': iso(DateTime(2026, 12, 3, 11)),
        }),
        '03.12.2026 10:00–11:00');
  });
}
