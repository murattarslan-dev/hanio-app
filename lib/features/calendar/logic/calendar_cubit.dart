import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/calendar_event.dart';
import '../data/calendar_repository.dart';

const trMonths = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık'
];
const trWeekdaysShort = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
const trWeekdays = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar'
];

/// Ay gorunumu izgarasi: ayin 1'ini iceren haftanin pazartesisinden, son
/// gununu iceren haftanin pazarina kadar (35 ya da 42 gun).
(DateTime, DateTime) monthGrid(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final last = DateTime(month.year, month.month + 1, 0);
  final start = first.subtract(Duration(days: first.weekday - 1));
  final end = last.add(Duration(days: 7 - last.weekday));
  return (start, end);
}

/// Gunun olaylarini TRY toplamina cevirir: (giris, cikis).
(double, double) moneyTotals(Iterable<CalendarEvent> events) {
  var inc = 0.0, out = 0.0;
  for (final e in events) {
    if (!e.type.isMoney) continue;
    final v = e.amountTry ?? e.amount ?? 0;
    if (e.type.isIncoming) {
      inc += v;
    } else {
      out += v;
    }
  }
  return (inc, out);
}

enum CalendarStatus { loading, loaded, error }

class CalendarState extends Equatable {
  const CalendarState({
    required this.month,
    required this.selected,
    this.status = CalendarStatus.loading,
    this.data = const CalendarData(),
    this.hidden = const {},
    this.busy = false,
    this.error,
  });

  /// Gorunen ay (gun = 1).
  final DateTime month;
  final DateTime selected;
  final CalendarStatus status;
  final CalendarData data;

  /// Filtrede gizlenen turler.
  final Set<CalendarEventType> hidden;

  /// Ay degisiminde arka plan yuklemesi (izgara yerinde kalir).
  final bool busy;
  final String? error;

  List<CalendarEvent> get visible =>
      data.events.where((e) => !hidden.contains(e.type)).toList();

  /// Gun -> olaylar (filtre uygulanmis).
  Map<DateTime, List<CalendarEvent>> get byDay {
    final out = <DateTime, List<CalendarEvent>>{};
    for (final e in visible) {
      (out[e.date] ??= []).add(e);
    }
    return out;
  }

  List<CalendarEvent> get selectedEvents =>
      byDay[dayOnly(selected)] ?? const [];

  /// Yalniz gorunen ayin (izgara kenarlari haric) olaylari.
  Iterable<CalendarEvent> get monthEvents => visible
      .where((e) => e.date.year == month.year && e.date.month == month.month);

  CalendarState copyWith({
    DateTime? month,
    DateTime? selected,
    CalendarStatus? status,
    CalendarData? data,
    Set<CalendarEventType>? hidden,
    bool? busy,
    String? error,
  }) =>
      CalendarState(
        month: month ?? this.month,
        selected: selected ?? this.selected,
        status: status ?? this.status,
        data: data ?? this.data,
        hidden: hidden ?? this.hidden,
        busy: busy ?? this.busy,
        error: error,
      );

  @override
  List<Object?> get props =>
      [month, selected, status, data, hidden, busy, error];
}

class CalendarCubit extends Cubit<CalendarState> {
  CalendarCubit(this._repo, {DateTime? initialDay, DateTime? today})
      : super(CalendarState(
          month: DateTime((initialDay ?? today ?? DateTime.now()).year,
              (initialDay ?? today ?? DateTime.now()).month),
          selected: dayOnly(initialDay ?? today ?? DateTime.now()),
        )) {
    load();
  }

  final CalendarRepository _repo;
  int _req = 0;

  Future<void> load() async {
    final req = ++_req;
    final (from, to) = monthGrid(state.month);
    emit(state.copyWith(
        busy: true,
        status: state.status == CalendarStatus.loaded
            ? CalendarStatus.loaded
            : CalendarStatus.loading));
    try {
      final data = await _repo.range(from, to);
      // Hizli ay degisiminde eski istegin cevabi yenisini ezmesin.
      if (isClosed || req != _req) return;
      emit(state.copyWith(
          status: CalendarStatus.loaded, data: data, busy: false));
    } catch (e) {
      if (isClosed || req != _req) return;
      emit(state.copyWith(
          status: CalendarStatus.error,
          busy: false,
          error: apiErrorMessage(e)));
    }
  }

  /// [delta] ay ileri/geri; secili gun yeni ayin ayni gunune (yoksa son gune) kayar.
  Future<void> shiftMonth(int delta) {
    final m = DateTime(state.month.year, state.month.month + delta);
    final lastDay = DateTime(m.year, m.month + 1, 0).day;
    final day = state.selected.day > lastDay ? lastDay : state.selected.day;
    emit(state.copyWith(
        month: m,
        selected: DateTime(m.year, m.month, day),
        data: const CalendarData()));
    return load();
  }

  Future<void> goToday([DateTime? now]) {
    final t = dayOnly(now ?? DateTime.now());
    final sameMonth =
        t.year == state.month.year && t.month == state.month.month;
    emit(state.copyWith(
        month: DateTime(t.year, t.month),
        selected: t,
        data: sameMonth ? null : const CalendarData()));
    return sameMonth ? Future.value() : load();
  }

  /// Izgara kenarindaki (onceki/sonraki ay) gune dokununca o aya gecilir.
  Future<void> select(DateTime day) {
    final d = dayOnly(day);
    if (d.year == state.month.year && d.month == state.month.month) {
      emit(state.copyWith(selected: d));
      return Future.value();
    }
    emit(state.copyWith(
        month: DateTime(d.year, d.month),
        selected: d,
        data: const CalendarData()));
    return load();
  }

  void toggleType(CalendarEventType t) {
    final h = {...state.hidden};
    if (!h.remove(t)) h.add(t);
    emit(state.copyWith(hidden: h));
  }
}
