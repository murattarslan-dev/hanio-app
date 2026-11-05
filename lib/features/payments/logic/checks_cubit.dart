import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../../../l10n/l10n.dart';
import '../data/payment_repository.dart';
import 'expense_math.dart' show shortMonthName;

// Durum etiketleri yasam dongusu dosyasinda (tek kaynak).
export 'check_lifecycle.dart' show checkStatusLabels;

Map<String, String> get checkKindLabels => {
      'check': l10nCurrent.paymentsCheckKindCheck,
      'promissory_note': l10nCurrent.paymentsCheckKindNote,
    };

/// API tarihini "10 Ara 2026" bicimine cevirir; bos/gecersizse ''.
String checkDate(Object? iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null ? '' : '${d.day} ${shortMonthName(d.month)} ${d.year}';
}

/// Vadeye kalan gun metni (portfoydekiler icin).
String dueText(int days) => days < 0
    ? l10nCurrent.paymentsCheckDueOverdue(-days)
    : days == 0
        ? l10nCurrent.paymentsCheckDueToday
        : l10nCurrent.paymentsDaysLeft(days);

enum ChecksStatus { loading, loaded, error }

class ChecksState extends Equatable {
  const ChecksState({
    this.status = ChecksStatus.loading,
    this.items = const [],
    this.filter = 'in_portfolio',
    this.kind = '',
    this.error,
  });

  final ChecksStatus status;
  final List<Map<String, dynamic>> items;

  /// Durum filtresi; '' = tumu.
  final String filter;

  /// Tur filtresi; '' = cek + senet.
  final String kind;
  final String? error;

  /// Portfoydekilerin toplami (para birimine gore).
  Map<String, double> get portfolioTotals {
    final out = <String, double>{};
    for (final c in items) {
      if (c['status'] != 'in_portfolio') continue;
      final cur = (c['currency'] ?? 'TRY').toString();
      out[cur] = (out[cur] ?? 0) + ((c['amount'] as num?)?.toDouble() ?? 0);
    }
    return out;
  }

  /// Portfoyde olup vadesi 7 gun icinde gelecek ya da gelmis olanlar.
  int get dueSoon => items
      .where((c) =>
          c['status'] == 'in_portfolio' &&
          ((c['days_to_due'] as num?)?.toInt() ?? 99) <= 7)
      .length;

  ChecksState copyWith(
          {ChecksStatus? status,
          List<Map<String, dynamic>>? items,
          String? filter,
          String? kind,
          String? error}) =>
      ChecksState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        kind: kind ?? this.kind,
        error: error,
      );

  @override
  List<Object?> get props => [status, items, filter, kind, error];
}

class ChecksCubit extends Cubit<ChecksState> {
  /// [status]: ilk durum filtresi (rota `?status=`); null = portfoy.
  ChecksCubit(this._repo, {String? status})
      : super(status == null
            ? const ChecksState()
            : ChecksState(filter: status)) {
    load();
  }

  final PaymentRepository _repo;

  Future<void> load() async {
    emit(state.copyWith(status: ChecksStatus.loading));
    final f = state.filter, k = state.kind;
    try {
      final items = await _repo.checks(status: f, kind: k);
      if (isClosed || f != state.filter || k != state.kind) return;
      emit(state.copyWith(status: ChecksStatus.loaded, items: items));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
          status: ChecksStatus.error, error: apiErrorMessage(e)));
    }
  }

  void setFilter(String f) {
    if (f == state.filter) return;
    emit(state.copyWith(filter: f));
    load();
  }

  void setKind(String k) {
    if (k == state.kind) return;
    emit(state.copyWith(kind: k));
    load();
  }
}

enum CheckDetailStatus { loading, loaded, error }

class CheckDetailState extends Equatable {
  const CheckDetailState({
    this.status = CheckDetailStatus.loading,
    this.check = const {},
    this.attachments = const [],
    this.events = const [],
    this.actions = const [],
    this.payment,
    this.endorsedPayment,
    this.error,
    this.busy = false,
  });

  final CheckDetailStatus status;

  /// Yasam dongusu aksiyonu suruyor (dugmeler kilitli).
  final bool busy;
  final Map<String, dynamic> check;
  final List<Map<String, dynamic>> attachments;

  /// Yasam dongusu gecmisi (eskiden yeniye).
  final List<Map<String, dynamic>> events;

  /// Uygulanabilir aksiyonlar (API): deposit | collect | bounce | return.
  final List<String> actions;
  final Map<String, dynamic>? payment; // alindigi tahsilat
  final Map<String, dynamic>? endorsedPayment; // verildigi odeme
  final String? error;

  bool get canEndorse => check['can_endorse'] == true;

  @override
  List<Object?> get props => [
        status,
        check,
        attachments,
        events,
        actions,
        payment,
        endorsedPayment,
        error,
        busy,
      ];

  CheckDetailState copyWith(
          {List<Map<String, dynamic>>? attachments, bool? busy}) =>
      CheckDetailState(
        status: status,
        check: check,
        attachments: attachments ?? this.attachments,
        events: events,
        actions: actions,
        payment: payment,
        endorsedPayment: endorsedPayment,
        busy: busy ?? this.busy,
      );
}

class CheckDetailCubit extends Cubit<CheckDetailState> {
  CheckDetailCubit(this._repo, this.id) : super(const CheckDetailState()) {
    load();
  }

  final PaymentRepository _repo;
  final String id;

  Map<String, dynamic>? _map(Object? v) =>
      v is Map ? Map<String, dynamic>.from(v) : null;

  List<Map<String, dynamic>> _maps(Object? v) => [
        for (final a in (v as List?) ?? const [])
          Map<String, dynamic>.from(a as Map)
      ];

  CheckDetailState _fromDetail(Map<String, dynamic> d) => CheckDetailState(
        status: CheckDetailStatus.loaded,
        check: _map(d['check']) ?? const {},
        attachments: _maps(d['attachments']),
        events: _maps(d['events']),
        actions: [for (final a in (d['actions'] as List?) ?? const []) '$a'],
        payment: _map(d['payment']),
        endorsedPayment: _map(d['endorsed_payment']),
      );

  Future<void> load() async {
    try {
      final d = await _repo.checkDetail(id);
      if (isClosed) return;
      emit(_fromDetail(d));
    } catch (e) {
      if (isClosed) return;
      emit(CheckDetailState(
          status: CheckDetailStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Yuklenmis dosyayi senede baglar.
  Future<void> addAttachment(Map<String, dynamic> file) async {
    final att = await _repo.addCheckAttachment(id, file);
    if (isClosed) return;
    emit(state.copyWith(attachments: [...state.attachments, att]));
  }

  /// Yasam dongusu aksiyonu (tahsile ver, tahsil, karsiliksiz, iade).
  /// Basarida guncel detay yansir; hata mesaji ya da null doner.
  Future<String?> act(String action,
      {String? accountId, DateTime? date, String? note}) async {
    // Cift gonderim olmasin: islem surerken ikinci aksiyon yok sayilir.
    if (state.busy) return null;
    emit(state.copyWith(busy: true));
    try {
      final d = await _repo.checkAction(id, action,
          accountId: accountId, date: date, note: note);
      if (isClosed) return null;
      emit(_fromDetail(d));
      return null;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(busy: false));
      return apiErrorMessage(e);
    }
  }

  Future<String?> removeAttachment(Map<String, dynamic> att) async {
    try {
      await _repo.deleteCheckAttachment(id, '${att['id']}');
      if (isClosed) return null;
      emit(state.copyWith(
          attachments:
              state.attachments.where((a) => a['id'] != att['id']).toList()));
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }
}
