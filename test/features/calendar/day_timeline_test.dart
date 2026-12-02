import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/calendar/data/calendar_event.dart';
import 'package:hanio_app/features/calendar/logic/day_timeline.dart';

CalendarEvent _ev(String type, String title,
        {String? time, String? end, String? endDate}) =>
    CalendarEvent.fromJson({
      'date': '2026-12-03',
      'type': type,
      'title': title,
      if (time != null) 'time': time,
      if (end != null) 'end_time': end,
      if (endDate != null) 'end_date': endDate,
      'ref_type': type,
      'ref_id': title,
    })!;

void main() {
  test('minutesOf', () {
    expect(minutesOf('09:30'), 570);
    expect(minutesOf('00:00'), 0);
    expect(minutesOf(null), isNull);
    expect(minutesOf('25:00'), isNull);
    expect(minutesOf('x'), isNull);
  });

  test('yalniz saatli ziyaret/gorev cizelgeye girer', () {
    final l = layoutDayTimeline([
      _ev('visit', 'A', time: '10:00', end: '11:30'),
      _ev('task', 'Saatsiz'),
      _ev('receivable', 'Para', time: '09:00'),
    ]);
    expect(l.blocks.map((b) => b.event.title), ['A']);
    expect(l.blocks.single.start, 600);
    expect(l.blocks.single.end, 690);
    expect(l.blocks.single.columns, 1);
    // En az 3 saatlik pencere.
    expect((l.firstHour, l.lastHour), (10, 13));
  });

  test('bitissiz olay varsayilan sureyle, ertesi gune tasan gun sonuna kadar',
      () {
    final l = layoutDayTimeline([
      _ev('task', 'Acik', time: '08:00'),
      _ev('task', 'Gece', time: '22:00', end: '01:00', endDate: '2026-12-04'),
    ]);
    final acik = l.blocks.firstWhere((b) => b.event.title == 'Acik');
    final gece = l.blocks.firstWhere((b) => b.event.title == 'Gece');
    expect((acik.start, acik.end, acik.openEnd), (480, 510, true));
    expect((gece.start, gece.end, gece.openEnd), (1320, 1440, false));
    expect((l.firstHour, l.lastHour), (8, 24));
  });

  test('cakisan olaylar yan yana sutunlara, ayrik olaylar tek sutun', () {
    final l = layoutDayTimeline([
      _ev('visit', 'A', time: '09:00', end: '11:00'),
      _ev('visit', 'B', time: '10:00', end: '10:30'),
      _ev('task', 'C', time: '10:45', end: '12:00'),
      _ev('task', 'D', time: '13:00', end: '14:00'),
    ]);
    TimelineBlock b(String t) => l.blocks.firstWhere((x) => x.event.title == t);
    // A, B, C ayni cakisma grubunda (A ile zincir); B bittikten sonra C 2. sutunu alir.
    expect((b('A').column, b('A').columns), (0, 2));
    expect((b('B').column, b('B').columns), (1, 2));
    expect((b('C').column, b('C').columns), (1, 2));
    expect((b('D').column, b('D').columns), (0, 1));
  });

  test('olay saat metni', () {
    String day(DateTime d) => '${d.day}.${d.month}';
    expect(eventTimeText(_ev('visit', 'A', time: '10:00'), day), '10:00');
    expect(eventTimeText(_ev('visit', 'A', time: '10:00', end: '11:30'), day),
        '10:00–11:30');
    expect(
        eventTimeText(
            _ev('task', 'A',
                time: '22:00', end: '01:00', endDate: '2026-12-04'),
            day),
        '22:00 – 4.12 01:00');
    expect(eventTimeText(_ev('task', 'A'), day), '');
  });
}
