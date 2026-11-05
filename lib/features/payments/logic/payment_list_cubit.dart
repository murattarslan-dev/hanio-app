import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/payment_repository.dart';
import 'payment_filter.dart';

enum PaymentListStatus { loading, loaded, error }

class PaymentListState extends Equatable {
  const PaymentListState({
    this.status = PaymentListStatus.loading,
    this.items = const [],
    this.filter = const PaymentFilter(),
    this.summary,
    this.summaryError,
    this.page = 1,
    this.pageSize = 20,
    this.total = 0,
    this.error,
  });

  final PaymentListStatus status;
  final List<Map<String, dynamic>> items;
  final PaymentFilter filter;

  /// Gun sonu / donem ozeti (GET /payments/summary). Yuklenemezse null.
  final Map<String, dynamic>? summary;

  /// Ozet yuklenemediyse hata metni (kartta "Tekrar dene" ile gosterilir).
  final String? summaryError;
  final int page;
  final int pageSize;
  final int total;
  final String? error;

  int get totalPages => total <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);

  PaymentListState copyWith({
    PaymentListStatus? status,
    List<Map<String, dynamic>>? items,
    PaymentFilter? filter,
    Map<String, dynamic>? Function()? summary,
    String? Function()? summaryError,
    int? page,
    int? total,
    String? error,
  }) =>
      PaymentListState(
        status: status ?? this.status,
        items: items ?? this.items,
        filter: filter ?? this.filter,
        summary: summary != null ? summary() : this.summary,
        summaryError: summaryError != null ? summaryError() : this.summaryError,
        page: page ?? this.page,
        pageSize: pageSize,
        total: total ?? this.total,
        error: error,
      );

  @override
  List<Object?> get props => [
        status,
        items,
        filter,
        summary,
        summaryError,
        page,
        pageSize,
        total,
        error
      ];
}

class PaymentListCubit extends Cubit<PaymentListState> {
  PaymentListCubit(this._repo,
      {DateTime Function()? now,
      PaymentFilter initialFilter = const PaymentFilter()})
      : _now = now ?? DateTime.now,
        super(PaymentListState(filter: initialFilter)) {
    load();
  }

  final PaymentRepository _repo;
  final DateTime Function() _now;

  /// Ozetin donemi: filtrede tarih varsa o, yoksa bugun (gun sonu).
  PaymentFilter get summaryFilter {
    final f = state.filter;
    if (f.from != null || f.to != null) return f;
    final t = PaymentFilter.today(_now());
    return f.copyWith(from: () => t.from, to: () => t.to);
  }

  /// Ozet bugune mi ait (karttaki baslik).
  bool get summaryIsToday =>
      state.filter.from == null && state.filter.to == null;

  Future<void> load() async {
    emit(state.copyWith(status: PaymentListStatus.loading));
    try {
      final r = await _repo.list(
          filter: state.filter, page: state.page, limit: state.pageSize);
      Map<String, dynamic>? sum;
      String? sumErr;
      try {
        sum = await _repo.summary(filter: summaryFilter);
      } catch (e) {
        // Ozet yan veridir: liste yine gosterilir, kartta hata + "Tekrar dene".
        sumErr = apiErrorMessage(e);
      }
      if (isClosed) return;
      emit(state.copyWith(
          status: PaymentListStatus.loaded,
          items: r.items,
          total: r.total,
          summary: () => sum,
          summaryError: () => sumErr));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
          status: PaymentListStatus.error, error: apiErrorMessage(e)));
    }
  }

  /// Yalniz ozeti yeniden dener (liste yerinde kalir).
  Future<void> retrySummary() async {
    try {
      final sum = await _repo.summary(filter: summaryFilter);
      if (isClosed) return;
      emit(state.copyWith(summary: () => sum, summaryError: () => null));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(summaryError: () => apiErrorMessage(e)));
    }
  }

  /// Filtre degisince ilk sayfadan yeniden yukler.
  void setFilter(PaymentFilter f) {
    if (f == state.filter) return;
    emit(state.copyWith(filter: f, page: 1));
    load();
  }

  void setPage(int p) {
    if (p < 1 || p > state.totalPages || p == state.page) return;
    emit(state.copyWith(page: p));
    load();
  }
}
